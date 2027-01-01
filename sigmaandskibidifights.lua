--[[
  SigmaAndSkibidi Fights
  TSB auto-fight script with a humanized auto block and a self-learning fight brain.

  Auto Block: Original work by Ayer (@aristooey)
  Source: https://gitlab.com/aristooey/open-source
  License: MIT License with Attribution Requirement (see LICENSE)

  This file keeps the credit "Original work by Ayer (@aristooey)" visibly in the
  script interface (Home tab, Settings tab, sidebar footer) and in the repository
  README and LICENSE.
]]

-- module: build_header.lua
local SSF: any = {}
local ipairs: any = ipairs
local pairs: any = pairs
SSF.Version = "1.9.0"
SSF.Name = "SigmaAndSkibidi Fights"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

SSF.Services = {
	Players = Players,
	RunService = RunService,
	ReplicatedStorage = ReplicatedStorage,
	UserInputService = UserInputService,
	VirtualInputManager = VirtualInputManager,
	TweenService = TweenService,
	HttpService = HttpService,
	Stats = Stats,
	TeleportService = TeleportService,
	Lighting = Lighting,
	Workspace = Workspace,
}

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
local Mouse = LocalPlayer:GetMouse()

SSF.LocalPlayer = LocalPlayer
SSF.PlayerGui = PlayerGui
SSF.Mouse = Mouse

SSF.Config = {
	Fights = {
		Enabled = false,
		Moveset = "StrongestHero",
		Style = "Normal",
		UseSkills = true,
		UseCombos = true,
		UseTechs = true,
		UseDashes = true,
		UseSideDashes = true,
		AutoAim = true,
		HumanAim = true,
		GuardApproach = true,
		UseUltimate = false,
		UltimateMode = "Auto",
		UltimateHealth = 0.4,
		UltimateFarMin = 15.0,
		TargetMode = "Auto",
		TargetKey = "",
		TargetLabel = "",
		Aggression = 0.55,
		DashCooldown = 3.0,
		SkillCooldown = 4.0,
		ForwardDashCooldown = 5.0,
		SideDashCooldown = 2.0,
		SkillCooldowns = {
			NormalPunch = 20.0,
			ConsecutivePunches = 15.0,
			Shove = 10.0,
			Uppercut = 20.0,
		},
	},
	AutoBlock = {
		Enabled = false,
		blockM1 = true,
		blockDash = true,
		blockConsecutivePunches = true,
		facingCheck = true,
		autoM1 = true,
		rotate = true,
		rotateMethod = "BodyGyro",
		rescale = 1.0,
		Humanize = true,
		ReactionMin = 0.04,
		ReactionMax = 0.07,
		SlowChance = 0.02,
		SlowExtraMax = 0.05,
		MissChance = 0.0,
		HoldJitter = 0.02,
		CounterDelayMin = 0.03,
		CounterDelayMax = 0.07,
	},
	Brain = {
		Training = false,
		LearningRate = 0.35,
		Exploration = 0.06,
		SaveEvery = 20,
		Humanize = true,
		APMLimit = 480,
		AimStyle = "Human",
		LearnFromMe = false,
		PatternWeight = 0.45,
		LearnEverything = true,
		TrainTypes = {
			sideDashes = true,
			dashes = true,
			combos = true,
			normalPunch = true,
			consecutivePunches = true,
			shove = true,
			uppercut = true,
		},
	},
	Recorder = {
		Enabled = false,
		MaxEvents = 4000,
		MinSamples = 2,
	},
	Keys = {
		Toggle = "E",
		Gui = "RightControl",
		AutoBlock = "B",
	},
	Extras = {
		AutoPersist = true,
		ActiveProfile = "custom",
		OpponentAdaptation = true,
		AdaptStrength = 0.18,
		ComboPractice = false,
		ComboTarget = "m1_chain_3",
		AutoRecover = false,
		RecoverRejoin = false,
		RecoverDelay = 2.5,
		AutoWake = false,
		WakeInterval = 0.55,
		KeybindGuard = true,
	},
}

local CONFIG = SSF.Config

SSF.Defaults = {
	Fights = table.clone(CONFIG.Fights),
	AutoBlock = table.clone(CONFIG.AutoBlock),
	Brain = table.clone(CONFIG.Brain),
	Recorder = table.clone(CONFIG.Recorder),
	Keys = table.clone(CONFIG.Keys),
	Extras = table.clone(CONFIG.Extras),
}
SSF.Defaults.Brain.TrainTypes = table.clone(CONFIG.Brain.TrainTypes)
SSF.Defaults.Brain.SkillCooldowns = nil
SSF.Defaults.Fights.SkillCooldowns = table.clone(CONFIG.Fights.SkillCooldowns)

-- module: humanize.luau
do
local Humanize: any = {}

Humanize.profile = {
	ReactionMin = 0.04,
	ReactionMax = 0.07,
	SlowChance = 0.02,
	SlowExtraMax = 0.05,
	Rescale = 1.0,
}

local seed: any = (os.time() * 7919 + math.floor(os.clock() * 1000000)) % 2147483647
local rng: any = Random.new(seed)

function Humanize.rng()
	return rng:NextNumber()
end

function Humanize.range(minValue: any, maxValue: any)
	if maxValue < minValue then
		minValue, maxValue = maxValue, minValue
	end
	return minValue + (maxValue - minValue) * rng:NextNumber()
end

function Humanize.gaussian(mean: any, deviation: any, low: any, high: any)
	local u1: any = math.max(rng:NextNumber(), 1e-9)
	local u2: any = rng:NextNumber()
	local z: any = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
	local value: any = mean + z * deviation
	if low then
		value = math.max(low, value)
	end
	if high then
		value = math.min(high, value)
	end
	return value
end

function Humanize.jitter(amount: any)
	if not amount or amount <= 0 then
		return 0
	end
	return (rng:NextNumber() * 2 - 1) * amount
end

function Humanize.chance(probability: any)
	if not probability or probability <= 0 then
		return false
	end
	if probability >= 1 then
		return true
	end
	return rng:NextNumber() < probability
end

function Humanize.now()
	return os.clock()
end

function Humanize.formatMs(seconds: any)
	return string.format("%d ms", math.floor(seconds * 1000 + 0.5))
end

function Humanize.setProfile(partial: any)
	if type(partial) ~= "table" then
		return Humanize.profile
	end
	for key, value in partial do
		if type(value) == "number" then
			Humanize.profile[key] = value
		end
	end
	return Humanize.profile
end

function Humanize.getProfile()
	local copy: any = {}
	for key, value in Humanize.profile do
		copy[key] = value
	end
	return copy
end

function Humanize.reactionDelay(minSeconds: any, maxSeconds: any, opts: any)
	opts = opts or {}
	local config: any = SSF and SSF.Config and SSF.Config.AutoBlock or nil
	local low: any = opts.min or minSeconds or (config and config.ReactionMin) or Humanize.profile.ReactionMin
	local high: any = opts.max or maxSeconds or (config and config.ReactionMax) or Humanize.profile.ReactionMax
	local slowChance: any = opts.slowChance or (config and config.SlowChance) or Humanize.profile.SlowChance
	local slowExtra: any = opts.slowExtra or (config and config.SlowExtraMax) or Humanize.profile.SlowExtraMax
	local scale: any = opts.scale or (config and config.rescale) or Humanize.profile.Rescale
	if high < low then
		low, high = high, low
	end
	low = math.max(0.01, low * scale)
	high = math.max(low, high * scale)
	local skew: any = rng:NextNumber() ^ 1.6
	local delay: any = low + (high - low) * skew
	if slowChance and slowChance > 0 and rng:NextNumber() < slowChance then
		delay += Humanize.range(0.02, math.max(0.02, slowExtra))
	end
	return math.clamp(delay, 0.01, 1.5)
end

function Humanize.holdTime(minSeconds: any, maxSeconds: any)
	local low: any = minSeconds or 0.04
	local high: any = maxSeconds or 0.075
	if high < low then
		low, high = high, low
	end
	return math.max(0.015, Humanize.range(low, high))
end

Humanize.apm = {}

local Governor: any = {}
Governor.__index = Governor

function Governor:tryConsume(cost: any, now: any)
	local amount: any = cost or 1
	local time: any = now or os.clock()
	local limit: any = self.limit
	local capacity: any = math.max(1, limit / 6)
	local refill: any = (time - self.last) * (limit / 60)
	if refill > 0 then
		self.tokens = math.min(capacity, self.tokens + refill)
		self.last = time
	end
	if self.tokens >= amount then
		self.tokens -= amount
		return true
	end
	return false
end

function Governor:setLimit(limit: any)
	self.limit = math.max(1, limit or 1)
	local capacity: any = math.max(1, self.limit / 6)
	self.tokens = math.min(self.tokens, capacity)
end

function Governor:getLimit()
	return self.limit
end

function Governor:available(now: any)
	local capacity: any = math.max(1, self.limit / 6)
	local refill: any = ((now or os.clock()) - self.last) * (self.limit / 60)
	if refill > 0 then
		self.tokens = math.min(capacity, self.tokens + refill)
		self.last = now or os.clock()
	end
	return self.tokens
end

function Humanize.apm.new(first: any, second: any)
	local limit: any = type(first) == "number" and first or (type(second) == "number" and second or 240)
	limit = math.max(1, limit)
	local capacity: any = math.max(1, limit / 6)
	return setmetatable({
		limit = limit,
		tokens = capacity,
		last = os.clock(),
	}, Governor)
end

setmetatable(Humanize.apm, {
	__call = function(_: any, first: any, second: any)
		return Humanize.apm.new(first, second)
	end,
})

SSF.Humanize = Humanize
end

-- module: world.luau
do
-- World perception
local World: any = {}

local STUN_ATTRIBUTES: any = {"Stunned", "Ragdolled", "IsStunned", "Downed", "Knocked", "InStun"}
local STUN_CHILDREN: any = {"Ragdoll", "RagdollSim", "Stunned"}
local STUN_STATES: any = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
}

local STYLE_ATTRIBUTES: any = {"Character", "Style", "CharacterName", "Class", "Fighter", "StyleName"}
local STYLE_VALUES: any = {"Character", "Style", "CharacterName", "StyleName"}

local liveFolder: any = Workspace:FindFirstChild("Live")
if not liveFolder then
	task.wait(2)
	liveFolder = Workspace:FindFirstChild("Live")
end
World.live = liveFolder

local lastHealth: any = {}
local lastSeen: any = {}
local cached: { any }? = nil
local cachedAt: any = -1
local CACHE_LIFETIME: any = 0.016

local rosterCache: any = nil
local rosterCacheAt: any = -1
local ROSTER_LIFETIME: any = 0.05
local dummyCache: any = nil
local dummyCacheAt: any = -1
local DUMMY_LIFETIME: any = 0.15
local MAX_SCAN_VISITS: any = 6000
local MAX_SCAN_DEPTH: any = 8

local rootOf: any

rootOf = function(character: any)
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local humanoidOf: any

humanoidOf = function(character: any)
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local flat: any

flat = function(vector: any)
	return Vector3.new(vector.X, 0, vector.Z)
end

local wrapAngle: any

wrapAngle = function(angle: any)
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

local playerLabel: any

playerLabel = function(player: any)
	local display: any = player.DisplayName
	if type(display) == "string" and #display > 0 then
		return display
	end
	return player.Name
end

local playerKey: any

playerKey = function(player: any)
	return "player:" .. tostring(player.UserId)
end

local dummyKey: any

dummyKey = function(character: any)
	local fullName: any = character:GetFullName()
	fullName = string.gsub(fullName, "^Workspace%.", "")
	return "dummy:" .. fullName
end

local characterKey: any

characterKey = function(character: any)
	local player: any = Players:GetPlayerFromCharacter(character)
	if player then
		return playerKey(player), "player", playerLabel(player)
	end
	return dummyKey(character), "dummy", character.Name
end

function World.isStunned(character: any)
	if not character then
		return false
	end
	for _, name in ipairs(STUN_ATTRIBUTES) do
		local value: any = character:GetAttribute(name)
		if value == true or value == 1 then
			return true
		end
	end
	for _, name in ipairs(STUN_CHILDREN) do
		if character:FindFirstChild(name) then
			return true
		end
	end
	local humanoid: any = humanoidOf(character)
	if humanoid then
		if humanoid.PlatformStand then
			return true
		end
		local ok, state = pcall(humanoid.GetState, humanoid)
		if ok and STUN_STATES[state] then
			return true
		end
	end
	return false
end

function World.isBlocking(character: any)
	if not character then
		return false
	end
	if character:GetAttribute("Blocking") == true then
		return true
	end
	if character == LocalPlayer.Character then
		local ok, down = pcall(function()
			return UserInputService:IsKeyDown(Enum.KeyCode.F)
		end)
		return ok and down == true
	end
	return false
end

function World.charStyle(character: any)
	if not character then
		return "Unknown"
	end
	for _, name in ipairs(STYLE_ATTRIBUTES) do
		local value: any = character:GetAttribute(name)
		if type(value) == "string" and #value > 0 then
			return value
		end
	end
	local player: any = Players:GetPlayerFromCharacter(character)
	if player then
		for _, name in ipairs(STYLE_ATTRIBUTES) do
			local value: any = player:GetAttribute(name)
			if type(value) == "string" and #value > 0 then
				return value
			end
		end
		for _, name in ipairs(STYLE_VALUES) do
			local child: any = player:FindFirstChild(name)
			if child and child:IsA("StringValue") and #child.Value > 0 then
				return child.Value
			end
		end
	end
	for _, name in ipairs(STYLE_VALUES) do
		local child: any = character:FindFirstChild(name)
		if child and child:IsA("StringValue") and #child.Value > 0 then
			return child.Value
		end
	end
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Tool") and (child.Name == "Axe" or child.Name == "Deagles") then
			return "Zombie"
		end
	end
	return "Unknown"
end

local sameTeam: any

sameTeam = function(character: any)
	local mine: any = LocalPlayer.Team
	local player: any = Players:GetPlayerFromCharacter(character)
	if mine and player and player.Team and player.Team == mine then
		return true
	end
	return false
end

local scanNonPlayerCharacters: any

scanNonPlayerCharacters = function(): { any }
	local now: any = os.clock()
	if dummyCache ~= nil and now - dummyCacheAt < DUMMY_LIFETIME then
		local valid: any = true
		for _, model in ipairs(dummyCache) do
			if model.Parent == nil then
				valid = false
				break
			end
		end
		if valid then
			return dummyCache
		end
	end
	local list: { any } = {}
	local seen: any = {}
	local visits: any = 0
	local walk: any
	walk = function(container: any, depth: any)
		if depth > MAX_SCAN_DEPTH or visits >= MAX_SCAN_VISITS then
			return
		end
		local ok, children = pcall(function()
			return container:GetChildren()
		end)
		if not ok or type(children) ~= "table" then
			return
		end
		for _, child in ipairs(children) do
			if visits >= MAX_SCAN_VISITS then
				return
			end
			visits += 1
			if child:IsA("Model") then
				if Players:GetPlayerFromCharacter(child) == nil then
					local humanoid: any = child:FindFirstChildOfClass("Humanoid")
					local root: any = child:FindFirstChild("HumanoidRootPart")
					if humanoid ~= nil and root ~= nil then
						if not seen[child] then
							seen[child] = true
							table.insert(list, child)
						end
					elseif depth < MAX_SCAN_DEPTH then
						walk(child, depth + 1)
					end
				end
			elseif child:IsA("Folder") or child:IsA("Configuration") then
				walk(child, depth + 1)
			end
		end
	end
	walk(Workspace, 0)
	dummyCache = list
	dummyCacheAt = now
	return list
end

local collectEnemyCharacters: any

collectEnemyCharacters = function(): { any }
	local list: { any } = {}
	local seen: any = {}
	local add: any
	add = function(character: any)
		if not character or seen[character] then
			return
		end
		if character == LocalPlayer.Character then
			return
		end
		if not character.Parent or not character:IsA("Model") then
			return
		end
		if sameTeam(character) then
			return
		end
		local humanoid: any = humanoidOf(character)
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		if not rootOf(character) then
			return
		end
		seen[character] = true
		table.insert(list, character)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			add(player.Character)
		end
	end
	for _, model in ipairs(scanNonPlayerCharacters()) do
		add(model)
	end
	return list
end

local describe: any

describe = function(character: any, mineRoot: any, now: any)
	local root: any = rootOf(character)
	local humanoid: any = humanoidOf(character)
	if not root or not humanoid then
		return nil
	end
	local position: any = root.Position
	local velocity: any = flat(root.AssemblyLinearVelocity)
	local flatDistance: any = 0
	if mineRoot then
		flatDistance = flat(position - mineRoot.Position).Magnitude
	end
	local health: any = humanoid.Health
	local previous: any = lastHealth[character]
	local lastDamageAt: any = 0
	if previous then
		lastDamageAt = previous.lastDamageAt
		if health < previous.health - 0.01 then
			lastDamageAt = now
		end
	end
	lastHealth[character] = {health = health, lastDamageAt = lastDamageAt}
	lastSeen[character] = now
	local style: any = World.charStyle(character)
	local dashAtt: any = character:GetAttribute("JustForwardDashed")
	local dashFlag: any = dashAtt == true or (type(dashAtt) == "number" and dashAtt ~= 0)
	local dashing: any = dashFlag or velocity.Magnitude >= 42
	local maxHealth: any = humanoid.MaxHealth
	local key, kind, label = characterKey(character)
	local player: any = Players:GetPlayerFromCharacter(character)
	local onTeam: any = sameTeam(character)
	return {
		key = key,
		kind = kind,
		label = label,
		player = player,
		onTeam = onTeam,
		character = character,
		root = root,
		humanoid = humanoid,
		name = character.Name,
		style = style,
		alive = health > 0,
		distance = (position - ((mineRoot and mineRoot.Position) or position)).Magnitude,
		flatDistance = flatDistance,
		health = health,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and health / maxHealth or 0,
		stunned = World.isStunned(character),
		blocking = World.isBlocking(character),
		dashing = dashing,
		velocity = velocity,
		vertical = root.AssemblyLinearVelocity.Y,
		moving = velocity.Magnitude >= 8,
		look = flat(root.CFrame.LookVector),
		position = position,
		lastDamageAt = lastDamageAt,
	}
end

local deadEntry: any

deadEntry = function(key: any, kind: any, label: any, character: any, mineRoot: any)
	local distance: any = 999
	if character then
		local root: any = rootOf(character)
		if root and mineRoot then
			distance = flat(root.Position - mineRoot.Position).Magnitude
		end
	end
	return {
		key = key,
		kind = kind,
		label = label,
		character = character,
		alive = false,
		health = 0,
		maxHealth = 0,
		hpRatio = 0,
		distance = distance,
		flatDistance = distance,
		stunned = false,
		blocking = false,
		dashing = false,
		velocity = Vector3.zero,
		vertical = 0,
		moving = false,
		look = Vector3.zero,
		position = Vector3.zero,
		name = character and character.Name or label,
	}
end

function World.enemies(refresh: any): { any }
	local now: any = os.clock()
	if not refresh and cached and now - cachedAt < CACHE_LIFETIME then
		return cached
	end
	local mine: any = LocalPlayer.Character
	local mineRoot: any = rootOf(mine)
	local list: { any } = {}
	for _, character in ipairs(collectEnemyCharacters()) do
		local info: any = describe(character, mineRoot, now)
		if info then
			table.insert(list, info)
		end
	end
	for character, seenAt in lastSeen do
		if now - seenAt > 20 then
			lastSeen[character] = nil
			lastHealth[character] = nil
		end
	end
	cached = list
	cachedAt = now
	return list
end

function World.bestTarget(preferStunned: any, stickyCharacter: any): any
	local list: { any } = World.enemies()
	if #list == 0 then
		return nil
	end
	local best: any = nil
	local bestScore: any = math.huge
	for _, info in ipairs(list) do
		local score: any = info.flatDistance
		if info.stunned then
			score -= preferStunned and 0.002 or 0.001
		end
		if info.blocking then
			score += 0.001
		end
		if score < bestScore then
			bestScore = score
			best = info
		end
	end
	if stickyCharacter ~= nil then
		for _, info in ipairs(list) do
			if info.character == stickyCharacter and info.flatDistance <= bestScore + 6.0 then
				return info
			end
		end
	end
	return best
end

function World.findByKey(key: any)
	if type(key) ~= "string" or #key == 0 then
		return nil
	end
	local mine: any = LocalPlayer.Character
	local mineRoot: any = rootOf(mine)
	local now: any = os.clock()
	local userId: any = string.match(key, "^player:(%d+)$")
	if userId ~= nil then
		local player: any = Players:GetPlayerByUserId(tonumber(userId))
		if player == nil or player == LocalPlayer then
			return nil
		end
		local label: any = playerLabel(player)
		local character: any = player.Character
		if character ~= nil then
			local info: any = describe(character, mineRoot, now)
			if info ~= nil then
				info.alive = info.health > 0
				return info
			end
		end
		return deadEntry(key, "player", label, character, mineRoot)
	end
	if string.sub(key, 1, 6) == "dummy:" then
		for _, model in ipairs(scanNonPlayerCharacters()) do
			if dummyKey(model) == key then
				local info: any = describe(model, mineRoot, now)
				if info ~= nil then
					info.alive = info.health > 0
					return info
				end
				return deadEntry(key, "dummy", model.Name, model, mineRoot)
			end
		end
		local label: any = string.match(key, "^dummy:(.+)$") or key
		return deadEntry(key, "dummy", label, nil, mineRoot)
	end
	return nil
end

function World.resolveTarget(mode: any, key: any, stickyCharacter: any, preferStunned: any)
	if mode == "Target" then
		local info: any = World.findByKey(key)
		if info ~= nil and info.alive == true then
			return info
		end
		return nil
	end
	local target: any = World.bestTarget(preferStunned ~= false, stickyCharacter)
	if target == nil and preferStunned ~= false then
		target = World.bestTarget(false, stickyCharacter)
	end
	return target
end

function World.roster(refresh: any)
	local now: any = os.clock()
	if not refresh and rosterCache ~= nil and now - rosterCacheAt < ROSTER_LIFETIME then
		return rosterCache
	end
	local mine: any = LocalPlayer.Character
	local mineRoot: any = rootOf(mine)
	local entries: any = {}
	local addPlayerEntry: any
	addPlayerEntry = function(player: any)
		local character: any = player.Character
		local humanoid: any = humanoidOf(character)
		local root: any = rootOf(character)
		local alive: any = humanoid ~= nil and root ~= nil and humanoid.Health > 0
		local health: any = humanoid and humanoid.Health or 0
		local maxHealth: any = humanoid and humanoid.MaxHealth or 0
		local distance: any = 0
		if root and mineRoot then
			distance = flat(root.Position - mineRoot.Position).Magnitude
		end
		local isSelf: any = player == LocalPlayer
		local label: any = playerLabel(player)
		if isSelf then
			label = label .. " (you)"
		end
		table.insert(entries, {
			key = playerKey(player),
			label = label,
			kind = isSelf and "self" or "player",
			alive = alive,
			health = health,
			maxHealth = maxHealth,
			hpRatio = maxHealth > 0 and health / maxHealth or 0,
			character = character,
			distance = distance,
		})
	end
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			addPlayerEntry(player)
		end
	end
	if LocalPlayer.Parent ~= nil then
		addPlayerEntry(LocalPlayer)
	end
	local dummies: any = {}
	for _, model in ipairs(scanNonPlayerCharacters()) do
		local humanoid: any = humanoidOf(model)
		local root: any = rootOf(model)
		if humanoid ~= nil and root ~= nil then
			local distance: any = 0
			if mineRoot then
				distance = flat(root.Position - mineRoot.Position).Magnitude
			end
			local health: any = humanoid.Health
			local maxHealth: any = humanoid.MaxHealth
			table.insert(dummies, {
				key = dummyKey(model),
				label = model.Name,
				kind = "dummy",
				alive = health > 0,
				health = health,
				maxHealth = maxHealth,
				hpRatio = maxHealth > 0 and health / maxHealth or 0,
				character = model,
				distance = distance,
			})
		end
	end
	table.sort(dummies, function(a: any, b: any)
		return tostring(a.label) < tostring(b.label)
	end)
	for _, entry in ipairs(dummies) do
		table.insert(entries, entry)
	end
	rosterCache = entries
	rosterCacheAt = now
	return entries
end

function World.yawTo(fromPosition: any, toPosition: any)
	local delta: any = flat(toPosition - fromPosition)
	if delta.Magnitude < 0.0001 then
		return nil
	end
	return math.atan2(-delta.X, -delta.Z)
end

function World.rotateCameraToward(camera: any, targetPosition: any, maxTurn: any, origin: any)
	if camera == nil then
		return
	end
	local cframe: any = camera.CFrame
	local position: any = cframe.Position
	local yawFrom: any = origin ~= nil and origin or position
	local wanted: any = World.yawTo(yawFrom, targetPosition)
	if wanted == nil then
		return
	end
	local look: any = cframe.LookVector
	local current: any = 0
	if flat(look).Magnitude > 0.0001 then
		current = math.atan2(-look.X, -look.Z)
	end
	local delta: any = wrapAngle(wanted - current)
	local turn: any = delta
	if maxTurn ~= nil and maxTurn > 0 then
		turn = math.clamp(delta, -maxTurn, maxTurn)
	end
	if math.abs(turn) < 0.0002 then
		return
	end
	camera.CFrame = CFrame.new(position) * CFrame.Angles(0, turn, 0) * cframe.Rotation
end

function World.rotateRootToward(character: any, targetPosition: any, maxTurn: any)
	local root: any = rootOf(character)
	if root == nil then
		return
	end
	local cframe: any = root.CFrame
	local wanted: any = World.yawTo(cframe.Position, targetPosition)
	if wanted == nil then
		return
	end
	local look: any = cframe.LookVector
	local current: any = 0
	if flat(look).Magnitude > 0.0001 then
		current = math.atan2(-look.X, -look.Z)
	end
	local delta: any = wrapAngle(wanted - current)
	local turn: any = delta
	if maxTurn ~= nil and maxTurn > 0 then
		turn = math.clamp(delta, -maxTurn, maxTurn)
	end
	if math.abs(turn) < 0.0002 then
		return
	end
	root.CFrame = CFrame.new(cframe.Position) * CFrame.Angles(0, turn, 0) * cframe.Rotation
end

function World.turnCamera(camera: any, radians: any)
	if camera == nil or radians == nil or math.abs(radians) < 0.00002 then
		return
	end
	local cframe: any = camera.CFrame
	camera.CFrame = CFrame.new(cframe.Position) * CFrame.Angles(0, radians, 0) * cframe.Rotation
end

function World.turnRoot(character: any, radians: any)
	local root: any = rootOf(character)
	if root == nil or radians == nil or math.abs(radians) < 0.00002 then
		return
	end
	local cframe: any = root.CFrame
	root.CFrame = CFrame.new(cframe.Position) * CFrame.Angles(0, radians, 0) * cframe.Rotation
end

local AIRBORNE_STATES: any = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
}

function World.me()
	local character: any = LocalPlayer.Character
	local root: any = rootOf(character)
	local humanoid: any = humanoidOf(character)
	local health: any = humanoid and humanoid.Health or 0
	local maxHealth: any = humanoid and humanoid.MaxHealth or 0
	local live: any = World.live or Workspace:FindFirstChild("Live")
	local fighting: any = false
	if character and live then
		fighting = character:IsDescendantOf(live)
	end
	local state: any = nil
	if humanoid then
		local ok, result = pcall(humanoid.GetState, humanoid)
		if ok then
			state = result
		end
	end
	local rootVelocity: any = root and root.AssemblyLinearVelocity or Vector3.zero
	return {
		character = character,
		root = root,
		humanoid = humanoid,
		health = health,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and health / maxHealth or 0,
		position = root and root.Position or Vector3.zero,
		alive = humanoid ~= nil and health > 0 and root ~= nil,
		fighting = fighting,
		blocking = World.isBlocking(character),
		stunned = World.isStunned(character),
		velocity = flat(rootVelocity),
		vertical = rootVelocity.Y,
		look = root and flat(root.CFrame.LookVector) or Vector3.zero,
		state = state,
		airborne = state ~= nil and AIRBORNE_STATES[state] == true,
	}
end

function World.clear()
	table.clear(lastHealth)
	table.clear(lastSeen)
	cached = nil
	cachedAt = -1
	rosterCache = nil
	rosterCacheAt = -1
	dummyCache = nil
	dummyCacheAt = -1
end

SSF.World = World
end

-- module: input.luau
do
-- Input layer: continuous holds with idempotent keyDown plus timed taps
local Input: any = {}
local Humanize: any = SSF.Humanize

Input.syntheticUntil = 0
local heldKeys: any = {}
local keyExpiry: any = {}
local tapToken: any = {}
local mouseDown: any = false
local mouseToken: any = 0
local lastWatchdog: any = 0
local KEY_WATCHDOG: any = 3.0

local noteSynthetic: any

noteSynthetic = function()
	Input.syntheticUntil = math.max(Input.syntheticUntil or 0, os.clock() + 0.12)
end

local sendKey: any

sendKey = function(isDown: any, keyCode: any)
	if not keyCode then
		return false
	end
	noteSynthetic()
	return pcall(function()
		VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
	end)
end

local pressMouseButton: any

pressMouseButton = function()
	noteSynthetic()
	if type(mouse1press) == "function" then
		local nativeOk: any = pcall(mouse1press)
		if nativeOk then
			return true
		end
	end
	return pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
	end)
end

local releaseMouseButton: any

releaseMouseButton = function()
	noteSynthetic()
	if type(mouse1release) == "function" then
		local nativeOk: any = pcall(mouse1release)
		if nativeOk then
			return true
		end
	end
	return pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
	end)
end

function Input.isDown(keyCode: any)
	return heldKeys[keyCode] == true
end

function Input.isHeld(keyCode: any)
	local ok, down = pcall(function()
		return UserInputService:IsKeyDown(keyCode)
	end)
	return ok and down == true
end

-- Holding a key only emits a press event on the first call; later calls just extend expiry.
function Input.keyDown(keyCode: any, holdFor: any)
	if not keyCode then
		return
	end
	local already: any = heldKeys[keyCode] == true
	if not already then
		heldKeys[keyCode] = true
		sendKey(true, keyCode)
	end
	local duration: any = holdFor or KEY_WATCHDOG
	keyExpiry[keyCode] = os.clock() + math.max(0.02, duration)
end

function Input.keyUp(keyCode: any)
	if not keyCode then
		return
	end
	if heldKeys[keyCode] then
		heldKeys[keyCode] = nil
		keyExpiry[keyCode] = nil
		sendKey(false, keyCode)
	end
end

function Input.tapKey(keyCode: any, holdSeconds: any)
	if not keyCode then
		return
	end
	local hold: any = math.clamp(tonumber(holdSeconds) or Humanize.holdTime(0.03, 0.055), 0.015, 1.5)
	local token: any = (tapToken[keyCode] or 0) + 1
	tapToken[keyCode] = token
	Input.keyDown(keyCode, hold + 0.3)
	task.delay(hold, function()
		if tapToken[keyCode] == token and heldKeys[keyCode] then
			Input.keyUp(keyCode)
		end
	end)
end

function Input.click(holdSeconds: any)
	local hold: any = math.clamp(tonumber(holdSeconds) or Humanize.holdTime(0.035, 0.06), 0.015, 2)
	mouseToken += 1
	local token: any = mouseToken
	if mouseDown then
		mouseDown = false
		releaseMouseButton()
	end
	mouseDown = true
	pressMouseButton()
	task.delay(hold, function()
		if mouseToken == token and mouseDown then
			mouseDown = false
			releaseMouseButton()
		end
	end)
end

function Input.releaseMouse()
	mouseToken += 1
	if mouseDown then
		mouseDown = false
		releaseMouseButton()
	end
end

function Input.dash(dirKeyCode: any)
	local dir: any = dirKeyCode
	local temp: any = dir ~= nil and heldKeys[dir] ~= true
	if temp then
		Input.keyDown(dir, 0.4)
	end
	task.delay(Humanize.range(0.008, 0.016), function()
		Input.tapKey(Enum.KeyCode.Q, Humanize.holdTime(0.03, 0.05))
	end)
	if temp then
		task.delay(Humanize.range(0.09, 0.13), function()
			if heldKeys[dir] and temp then
				Input.keyUp(dir)
			end
		end)
	end
end

function Input.stop()
	for keyCode in heldKeys do
		sendKey(false, keyCode)
	end
	table.clear(heldKeys)
	table.clear(keyExpiry)
	table.clear(tapToken)
	mouseToken += 1
	if mouseDown then
		mouseDown = false
		releaseMouseButton()
	end
end

local watchdog: any = RunService.Heartbeat:Connect(function()
	local now: any = os.clock()
	if now - lastWatchdog < 0.1 then
		return
	end
	lastWatchdog = now
	for keyCode, expiresAt in keyExpiry do
		if expiresAt <= now and heldKeys[keyCode] then
			Input.keyUp(keyCode)
		end
	end
end)

function Input.destroy()
	if watchdog then
		watchdog:Disconnect()
		watchdog = nil
	end
	Input.stop()
end

SSF.Input = Input
end

-- module: recorder.luau
do
-- Recorder: captures manual inputs, mines combo rhythms, and feeds the brain
local Recorder: any = {}

local FOLDER: any = "SigmaAndSkibidiFights"
local SAVE_PATH: any = FOLDER .. "/input_v1.json"
local SAVE_VERSION: any = 1
local DEFAULT_MAX_EVENTS: any = 4000
local DEFAULT_MIN_SAMPLES: any = 2

local UIS: any = SSF.Services.UserInputService
local Input: any = SSF.Input

local KEY_EVENTS: any = {
	[Enum.KeyCode.W] = "W",
	[Enum.KeyCode.A] = "A",
	[Enum.KeyCode.S] = "S",
	[Enum.KeyCode.D] = "D",
	[Enum.KeyCode.Q] = "Q",
	[Enum.KeyCode.F] = "F",
	[Enum.KeyCode.Space] = "Space",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.G] = "G",
	[Enum.KeyCode.R] = "R",
}

local VALID_KEY_CODES: any = {
	W = true,
	A = true,
	S = true,
	D = true,
	Q = true,
	F = true,
	Space = true,
	["1"] = true,
	["2"] = true,
	["3"] = true,
	["4"] = true,
	G = true,
	R = true,
	M1 = true,
}

local isValidKeyCode: any

isValidKeyCode = function(code: any): boolean
	return type(code) == "string" and VALID_KEY_CODES[code] == true
end

local PATTERN_IDS: any = {
	"m1_chain_3", "m1_four", "m1_3_normal", "m1_2_cp_m1_np",
	"cp_uppercut_normal", "uppercut_normal", "m1_3_shove", "m1_3_cp",
	"downslam_cp", "uppercut_catch_shove", "shove_poke", "normal_punch_poke",
	"consecutive_punches", "forward_dash", "side_catch", "side_evade",
}

local FOCUS_CATEGORIES: any = {
	sideDashes = { "side_catch", "side_evade" },
	dashes = { "forward_dash", "side_catch" },
	combos = {
		"m1_chain_3", "m1_four", "m1_3_normal", "m1_2_cp_m1_np",
		"cp_uppercut_normal", "uppercut_normal", "m1_3_shove", "m1_3_cp",
		"downslam_cp", "uppercut_catch_shove",
	},
	normalPunch = { "m1_3_normal", "m1_2_cp_m1_np", "cp_uppercut_normal", "uppercut_normal", "normal_punch_poke" },
	consecutivePunches = { "m1_2_cp_m1_np", "cp_uppercut_normal", "m1_3_cp", "downslam_cp", "consecutive_punches" },
	shove = { "m1_3_shove", "uppercut_catch_shove", "shove_poke" },
	uppercut = { "cp_uppercut_normal", "uppercut_normal", "uppercut_catch_shove" },
}

local allowedByFocus: any

allowedByFocus = function(patternId: any): any
	if type(patternId) ~= "string" then
		return false
	end
	local brain: any = nil
	if CONFIG ~= nil then
		brain = CONFIG.Brain
	end
	if brain == nil or brain.LearnEverything ~= false then
		return true
	end
	local trainTypes: any = brain.TrainTypes
	if type(trainTypes) ~= "table" then
		return false
	end
	for category, ids in pairs(FOCUS_CATEGORIES) do
		if trainTypes[category] == true then
			for _, id in ipairs(ids) do
				if id == patternId then
					return true
				end
			end
		end
	end
	return false
end

local events: any = {}
local active: any = {}
local mined: any = nil
local minedDirty: any = true
local dirty: any = false
local started: any = false
local saving: any = false
local beganConn: any = nil
local endedConn: any = nil
local heartbeatConn: any = nil
local lastSaveAt: any = 0

local fsFunction: any

fsFunction = function(name: any)
	local ok, fn = pcall(function()
		local env: any = _G
		if type(env) == "table" then
			local f: any = env[name]
			if type(f) == "function" then
				return f
			end
		end
		if type(getgenv) == "function" then
			local g: any = getgenv()
			if type(g) == "table" then
				local f: any = g[name]
				if type(f) == "function" then
					return f
				end
			end
		end
		return nil
	end)
	if ok and type(fn) == "function" then
		return fn
	end
	return nil
end

local maxEventsValue: any

maxEventsValue = function()
	local cfg: any = CONFIG.Recorder
	local n: any = cfg and tonumber(cfg.MaxEvents) or DEFAULT_MAX_EVENTS
	return math.clamp(math.floor(n), 64, 20000)
end

local minSamplesValue: any

minSamplesValue = function()
	local cfg: any = CONFIG.Recorder
	local n: any = cfg and tonumber(cfg.MinSamples) or DEFAULT_MIN_SAMPLES
	return math.clamp(math.floor(n), 1, 20)
end

local codeOf: any

codeOf = function(inputObject: any)
	if inputObject == nil then
		return nil
	end
	local kind: any = inputObject.UserInputType
	if kind == Enum.UserInputType.MouseButton1 then
		return "M1"
	end
	if kind ~= Enum.UserInputType.Keyboard then
		return nil
	end
	return KEY_EVENTS[inputObject.KeyCode]
end

local guiCapturing: any

guiCapturing = function()
	local ok, api = pcall(function()
		return getgenv().sigmaandskibidifights
	end)
	if not ok or type(api) ~= "table" then
		return false
	end
	local gui: any = api.gui
	if type(gui) ~= "table" or type(gui.isCapturing) ~= "function" then
		return false
	end
	local okCap, capturing = pcall(gui.isCapturing)
	return okCap and capturing == true
end

local canRecord: any

canRecord = function()
	if not started then
		return false
	end
	local cfg: any = CONFIG.Recorder
	if cfg == nil or cfg.Enabled ~= true then
		return false
	end
	if CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true then
		return false
	end
	local okFocused, focused = pcall(function()
		return UIS:GetFocusedTextBox()
	end)
	if okFocused and focused ~= nil then
		return false
	end
	if guiCapturing() then
		return false
	end
	return true
end

local syntheticBlocked: any

syntheticBlocked = function(now: any)
	local untilAt: any = 0
	if Input ~= nil then
		untilAt = tonumber(Input.syntheticUntil) or 0
	end
	return now < untilAt
end

local trimEvents: any

trimEvents = function()
	local maxEvents: any = maxEventsValue()
	if #events <= maxEvents then
		return
	end
	local drop: any = math.max(1, math.floor(#events / 4))
	local kept: any = {}
	for i = drop + 1, #events do
		kept[#kept + 1] = events[i]
	end
	events = kept
end

local onBegan: any

onBegan = function(inputObject: any, gameProcessed: any)
	if gameProcessed then
		return
	end
	if not canRecord() then
		return
	end
	local code: any = codeOf(inputObject)
	if code == nil or active[code] ~= nil then
		return
	end
	local now: any = os.clock()
	if syntheticBlocked(now) then
		return
	end
	local entry: any = { t = now, k = code, hold = 0 }
	events[#events + 1] = entry
	active[code] = entry
	trimEvents()
	dirty = true
	minedDirty = true
end

local onEnded: any

onEnded = function(inputObject: any, gameProcessed: any)
	local code: any = codeOf(inputObject)
	if code == nil then
		return
	end
	local entry: any = active[code]
	if entry == nil then
		return
	end
	active[code] = nil
	local now: any = os.clock()
	if syntheticBlocked(now) then
		return
	end
	local hold: any = now - entry.t
	if gameProcessed and hold < 0 then
		hold = 0
	end
	entry.hold = math.clamp(hold, 0, 5)
	minedDirty = true
	dirty = true
end

local readSave: any

readSave = function()
	local readFn: any = fsFunction("readfile")
	if readFn == nil then
		return nil
	end
	local isFn: any = fsFunction("isfile")
	if isFn ~= nil then
		local okExists, exists = pcall(isFn, SAVE_PATH)
		if not okExists or exists ~= true then
			return nil
		end
	end
	local okRead, raw = pcall(readFn, SAVE_PATH)
	if not okRead or type(raw) ~= "string" or #raw == 0 then
		return nil
	end
	local okDec, decoded = pcall(function()
		return SSF.Services.HttpService:JSONDecode(raw)
	end)
	if not okDec or type(decoded) ~= "table" then
		return nil
	end
	return decoded
end

local sanitizeLoaded: any

sanitizeLoaded = function(decoded: any)
	if type(decoded) ~= "table" or decoded.version ~= SAVE_VERSION then
		return false
	end
	local raw: any = decoded.events
	if type(raw) ~= "table" then
		return false
	end
	local maxEvents: any = maxEventsValue()
	local clean: any = {}
	local startIndex: any = 1
	if #raw > maxEvents then
		startIndex = #raw - maxEvents + 1
	end
	local maxT: any = -math.huge
	for i = startIndex, #raw do
		local item: any = raw[i]
		if type(item) == "table" then
			local t: any = tonumber(item.t)
			local k: any = item.k
			local hold: any = tonumber(item.hold) or 0
			if t ~= nil and t == t and t ~= math.huge and t ~= -math.huge and isValidKeyCode(k) then
				if hold ~= hold or hold == math.huge or hold == -math.huge then
					hold = 0
				end
				hold = math.clamp(hold, 0, 5)
				clean[#clean + 1] = { t = t, k = k, hold = hold }
				if t > maxT then
					maxT = t
				end
			end
		end
	end
	if #clean == 0 then
		events = {}
		active = {}
		return true
	end
	local shift: any = os.clock() - maxT - 0.25
	for _, item in ipairs(clean) do
		item.t += shift
	end
	events = clean
	active = {}
	return true
end

local median: any

median = function(values: any)
	local n: any = #values
	if n == 0 then
		return nil
	end
	for i = 2, n do
		local v: any = values[i]
		local j: any = i - 1
		while j >= 1 and values[j] > v do
			values[j + 1] = values[j]
			j -= 1
		end
		values[j + 1] = v
	end
	if n % 2 == 1 then
		return values[(n + 1) // 2]
	end
	return (values[n // 2] + values[n // 2 + 1]) * 0.5
end

local newCounter: any

newCounter = function()
	local counts: any = {}
	local timings: any = {
		m1Gap = {},
		jumpToM1 = {},
		cpToM1 = {},
		cpToUpper = {},
		upperNormal = {},
		shoveToM1 = {},
		downslamCp = {},
		upperCatch = {},
	}
	return counts, timings
end

local nextEventAfter: any

nextEventAfter = function(source: any, startIndex: any, accepted: any, maxGap: any)
	for i = startIndex + 1, #source do
		local item: any = source[i]
		if item.t - source[startIndex].t > maxGap then
			break
		end
		if type(accepted) == "function" then
			if accepted(item) then
				return item
			end
		elseif type(accepted) == "table" and accepted[item.k] then
			return item
		end
	end
	return nil
end

local heldAt: any

heldAt = function(source: any, key: any, at: any, window: any)
	local lookback: any = window or 0.7
	for i = #source, 1, -1 do
		local item: any = source[i]
		if item.t > at + 0.03 then
			continue
		end
		if item.t < at - lookback then
			break
		end
		if item.k == key then
			local hold: any = tonumber(item.hold) or 0
			if at <= item.t + math.max(hold, 0.0) + 0.04 then
				return true
			end
		end
	end
	return false
end

local spacePressFor: any

spacePressFor = function(source: any, m1Event: any)
	local best: any = nil
	for i = #source, 1, -1 do
		local item: any = source[i]
		if item.k == "Space" then
			local dt: any = m1Event.t - item.t
			if dt >= -0.015 and dt <= 0.62 then
				local hold: any = tonumber(item.hold) or 0
				if item.t + hold + 0.08 >= m1Event.t then
					best = item
					break
				end
			elseif dt > 0.62 then
				break
			end
		end
	end
	return best
end

local analyze: any

analyze = function()
	if not minedDirty and mined ~= nil then
		return mined
	end
	local counts, timings = newCounter()
	local minSamples: any = minSamplesValue()
	local eventIndex: any = {}
	local m1List: any = {}
	for i, item in ipairs(events) do
		eventIndex[item] = i
		if item.k == "M1" then
			m1List[#m1List + 1] = item
		end
	end
	local M1_GAP: any = 0.9
	local ACTION_GAP: any = 1.0
	local isSkill: any
	isSkill = function(x: any): boolean
		return x.k == "1" or x.k == "2" or x.k == "3" or x.k == "4"
	end
	for i = 2, #m1List do
		local gap: any = m1List[i].t - m1List[i - 1].t
		if gap >= 0.06 and gap <= 0.7 then
			timings.m1Gap[#timings.m1Gap + 1] = gap
		end
	end
	local specialM1: any = {}
	local chains: any = {}
	local currentChain: any = nil
	local prevM1: any = nil
	local prevM1Index: any = 0
	for _, m1 in ipairs(m1List) do
		local m1Index: any = eventIndex[m1]
		local newChain: any = false
		if currentChain == nil or m1.t - prevM1.t > M1_GAP then
			newChain = true
		else
			for j = prevM1Index + 1, m1Index - 1 do
				local k: any = events[j].k
				if k == "1" or k == "2" or k == "3" or k == "4" or k == "Q" then
					newChain = true
					break
				end
			end
		end
		if newChain then
			currentChain = {}
			chains[#chains + 1] = currentChain
		end
		currentChain[#currentChain + 1] = m1
		prevM1 = m1
		prevM1Index = m1Index
		if #currentChain % 4 == 0 then
			local sp: any = spacePressFor(events, m1)
			if sp ~= nil then
				local hold: any = tonumber(sp.hold) or 0
				local sHeld: any = heldAt(events, "S", m1.t, 0.5)
				if hold <= 0.25 and not sHeld then
					specialM1[m1] = true
					local jumpDelay: any = m1.t - sp.t
					if jumpDelay >= 0.015 and jumpDelay <= 0.2 then
						timings.jumpToM1[#timings.jumpToM1 + 1] = jumpDelay
					end
				end
			end
		end
	end
	local classifyPlain: any
	classifyPlain = function(seq: any)
		local n: any = #seq
		if n == 0 then
			return
		end
		if n >= 4 then
			counts.m1_four = (counts.m1_four or 0) + math.floor(n / 4)
			return
		end
		if n ~= 3 then
			return
		end
		local li: any = eventIndex[seq[3]]
		if li == nil then
			return
		end
		local followed: any = false
		local nextM1: any = nextEventAfter(events, li, function(x: any) return x.k == "M1" end, M1_GAP)
		if nextM1 ~= nil and specialM1[nextM1] then
			followed = true
		end
		if not followed then
			local nextSkill: any = nextEventAfter(events, li, isSkill, 0.95)
			if nextSkill ~= nil then
				followed = true
			end
		end
		if not followed then
			counts.m1_chain_3 = (counts.m1_chain_3 or 0) + 1
		end
	end
	for _, chain in ipairs(chains) do
		local seq: any = {}
		for _, m1 in ipairs(chain) do
			if specialM1[m1] then
				classifyPlain(seq)
				seq = {}
			else
				seq[#seq + 1] = m1
			end
		end
		classifyPlain(seq)
	end
	local contextBefore: any
	contextBefore = function(skillIndex: any)
		local count: any = 0
		local first: any = true
		local prevT: any = events[skillIndex].t
		local j: any = skillIndex - 1
		while j >= 1 do
			local item: any = events[j]
			local gapLimit: any = first and ACTION_GAP or M1_GAP
			if prevT - item.t > gapLimit then
				break
			end
			if item.k == "M1" then
				if specialM1[item] then
					if count == 0 then
						return 0, item
					end
					break
				end
				count += 1
				first = false
				prevT = item.t
			elseif item.k == "1" or item.k == "2" or item.k == "3" or item.k == "4" or item.k == "Q" then
				break
			end
			j -= 1
		end
		return count, nil
	end
	local findNext: any
	findNext = function(startIndex: any, maxGap: any, accept: any, stopAtSkill: any)
		local baseT: any = events[startIndex].t
		for i = startIndex + 1, #events do
			local item: any = events[i]
			if item.t - baseT > maxGap then
				break
			end
			if accept(item) then
				return item
			end
			if stopAtSkill and isSkill(item) then
				break
			end
		end
		return nil
	end
	local findPrevSkill: any
	findPrevSkill = function(startIndex: any, key: any, maxGap: any)
		local baseT: any = events[startIndex].t
		for i = startIndex - 1, 1, -1 do
			local item: any = events[i]
			if baseT - item.t > maxGap then
				break
			end
			if item.k == key then
				return item
			end
			if isSkill(item) or item.k == "Q" or item.k == "M1" then
				break
			end
		end
		return nil
	end
	for si, item in ipairs(events) do
		local k: any = item.k
		if k == "1" then
			counts.normal_punch_poke = (counts.normal_punch_poke or 0) + 1
			local plain, down = contextBefore(si)
			if down == nil and plain == 3 then
				counts.m1_3_normal = (counts.m1_3_normal or 0) + 1
			end
		elseif k == "2" then
			counts.consecutive_punches = (counts.consecutive_punches or 0) + 1
			local plain, down = contextBefore(si)
			if down ~= nil then
				counts.downslam_cp = (counts.downslam_cp or 0) + 1
				timings.downslamCp[#timings.downslamCp + 1] = item.t - down.t
			elseif plain == 3 then
				counts.m1_3_cp = (counts.m1_3_cp or 0) + 1
			elseif plain == 2 then
				local nextM1: any = findNext(si, 1.8, function(x: any) return x.k == "M1" end, true)
				if nextM1 ~= nil and not specialM1[nextM1] then
					local nextIdx: any = eventIndex[nextM1]
					local nextNP: any = nil
					if nextIdx ~= nil then
						nextNP = findNext(nextIdx, 0.72, function(x: any) return x.k == "1" end, true)
					end
					if nextNP ~= nil then
						counts.m1_2_cp_m1_np = (counts.m1_2_cp_m1_np or 0) + 1
						timings.cpToM1[#timings.cpToM1 + 1] = nextM1.t - item.t
					end
				end
			end
		elseif k == "3" then
			local plain, down = contextBefore(si)
			local nextM1: any = findNext(si, 0.8, function(x: any) return x.k == "M1" end, true)
			if down == nil and plain == 3 then
				counts.m1_3_shove = (counts.m1_3_shove or 0) + 1
				if nextM1 ~= nil then
					timings.shoveToM1[#timings.shoveToM1 + 1] = nextM1.t - item.t
				end
			elseif down == nil and plain ~= 3 and nextM1 ~= nil then
				counts.shove_poke = (counts.shove_poke or 0) + 1
				timings.shoveToM1[#timings.shoveToM1 + 1] = nextM1.t - item.t
			end
		elseif k == "4" then
			local nextNP: any = findNext(si, 0.7, function(x: any) return x.k == "1" end, true)
			local prevCP: any = findPrevSkill(si, "2", 1.3)
			if prevCP ~= nil and nextNP ~= nil then
				counts.cp_uppercut_normal = (counts.cp_uppercut_normal or 0) + 1
				timings.cpToUpper[#timings.cpToUpper + 1] = item.t - prevCP.t
				timings.upperNormal[#timings.upperNormal + 1] = nextNP.t - item.t
			elseif nextNP ~= nil then
				counts.uppercut_normal = (counts.uppercut_normal or 0) + 1
				timings.upperNormal[#timings.upperNormal + 1] = nextNP.t - item.t
			end
			local sideQ: any = findNext(si, 1.25, function(x: any)
				if x.k ~= "Q" then
					return false
				end
				if heldAt(events, "W", x.t, 0.5) then
					return false
				end
				return heldAt(events, "A", x.t, 0.5) or heldAt(events, "D", x.t, 0.5) or heldAt(events, "S", x.t, 0.5)
			end, true)
			if sideQ ~= nil then
				local qi: any = eventIndex[sideQ]
				local shove: any = nil
				if qi ~= nil then
					shove = findNext(qi, 1.0, function(x: any) return x.k == "3" end, true)
				end
				if shove ~= nil then
					counts.uppercut_catch_shove = (counts.uppercut_catch_shove or 0) + 1
					timings.upperCatch[#timings.upperCatch + 1] = sideQ.t - item.t
				end
			end
		end
	end
	local recentActionAt: any = -99
	for _, item in ipairs(events) do
		if item.k == "M1" or item.k == "1" or item.k == "2" or item.k == "3" or item.k == "4" or item.k == "Space" or item.k == "G" or item.k == "R" then
			recentActionAt = item.t
		elseif item.k == "Q" then
			if heldAt(events, "W", item.t, 0.5) then
				counts.forward_dash = (counts.forward_dash or 0) + 1
			elseif heldAt(events, "A", item.t, 0.5) or heldAt(events, "D", item.t, 0.5) or heldAt(events, "S", item.t, 0.5) then
				if item.t - recentActionAt <= 1.25 then
					counts.side_catch = (counts.side_catch or 0) + 1
				else
					counts.side_evade = (counts.side_evade or 0) + 1
				end
			end
		end
	end
	local result: any = { counts = counts, timings = {} }
	for name, values in pairs(timings) do
		if #values >= minSamples then
			result.timings[name] = median(values)
		end
	end
	mined = result
	minedDirty = false
	return mined
end

function Recorder.getTiming()
	local result: any = analyze()
	return table.clone(result.timings)
end

function Recorder.planBonus(planId: any)
	if type(planId) ~= "string" then
		return 0
	end
	if not allowedByFocus(planId) then
		return 0
	end
	local result: any = analyze()
	local count: any = tonumber(result.counts[planId]) or 0
	local minSamples: any = minSamplesValue()
	if count < minSamples then
		return 0
	end
	local fullAt: any = math.max(minSamples + 1, minSamples * 2)
	return math.clamp(count / fullAt, 0, 1)
end

function Recorder.getPatterns()
	local result: any = analyze()
	local out: any = {}
	for _, id in ipairs(PATTERN_IDS) do
		if allowedByFocus(id) then
			local count: any = tonumber(result.counts[id]) or 0
			if count > 0 then
				out[id] = count
			end
		end
	end
	return out
end

function Recorder.save()
	if saving then
		return false
	end
	saving = true
	local writeFn: any = fsFunction("writefile")
	if writeFn == nil then
		saving = false
		return false
	end
	local okEnc, encoded = pcall(function()
		return SSF.Services.HttpService:JSONEncode({
			version = SAVE_VERSION,
			savedAt = os.time(),
			events = events,
		})
	end)
	if not okEnc or type(encoded) ~= "string" then
		saving = false
		return false
	end
	local makeFn: any = fsFunction("makefolder")
	if makeFn ~= nil then
		pcall(makeFn, FOLDER)
	end
	local okWrite: any = pcall(writeFn, SAVE_PATH, encoded)
	if okWrite then
		dirty = false
		lastSaveAt = os.clock()
	end
	saving = false
	return okWrite == true
end

function Recorder.load()
	local decoded: any = readSave()
	if decoded == nil then
		return false
	end
	local ok: any = sanitizeLoaded(decoded)
	if ok then
		minedDirty = true
		dirty = false
	end
	return ok
end

function Recorder.clear()
	events = {}
	active = {}
	mined = nil
	minedDirty = true
	dirty = true
	Recorder.save()
	return true
end

Recorder.reset = Recorder.clear

function Recorder.getStats()
	local result: any = analyze()
	local minSamples: any = minSamplesValue()
	local patternCount: any = 0
	local sampleCount: any = 0
	for _, id in ipairs(PATTERN_IDS) do
		if allowedByFocus(id) then
			local count: any = tonumber(result.counts[id]) or 0
			if count >= minSamples then
				patternCount += 1
			end
			sampleCount += count
		end
	end
	local timingCount: any = 0
	for _ in pairs(result.timings) do
		timingCount += 1
	end
	local cfg: any = CONFIG.Recorder
	return {
		enabled = cfg ~= nil and cfg.Enabled == true,
		recording = canRecord(),
		started = started,
		events = #events,
		patterns = patternCount,
		samples = sampleCount,
		timings = timingCount,
	}
end

function Recorder.getEvents()
	local out: any = {}
	for index, item in ipairs(events) do
		out[index] = { t = item.t, k = item.k, hold = item.hold }
	end
	return out
end

function Recorder.exportReplay()
	local out: any = {}
	local firstT: any = #events > 0 and events[1].t or 0
	local duration: any = 0
	for index, item in ipairs(events) do
		local t: any = math.max(0, item.t - firstT)
		if t > duration then
			duration = t
		end
		out[index] = { t = t, k = item.k, hold = item.hold }
	end
	return {
		format = "ssf-replay",
		version = 1,
		exportedAt = os.time(),
		eventCount = #out,
		duration = duration,
		events = out,
	}
end

function Recorder.importReplay(decoded: any): (boolean, string)
	if type(decoded) ~= "table" then
		return false, "Invalid replay data."
	end
	if decoded.format ~= "ssf-replay" then
		return false, "Unsupported replay format."
	end
	if tonumber(decoded.version) ~= 1 then
		return false, "Unsupported replay version."
	end
	local raw: any = decoded.events
	if type(raw) ~= "table" or #raw == 0 then
		return false, "Replay has no events."
	end
	local cleanRaw: any = {}
	local maxCount: any = maxEventsValue()
	local startIndex: any = 1
	if #raw > maxCount then
		startIndex = #raw - maxCount + 1
	end
	for index = startIndex, #raw do
		local item: any = raw[index]
		if type(item) ~= "table" then
			return false, "Replay has invalid events."
		end
		local t: any = tonumber(item.t)
		local k: any = item.k
		local hold: any = tonumber(item.hold) or 0
		if t == nil or t ~= t or t == math.huge or t == -math.huge or t < 0 or not isValidKeyCode(k) then
			return false, "Replay has invalid events."
		end
		if hold ~= hold or hold == math.huge or hold == -math.huge then
			hold = 0
		end
		cleanRaw[#cleanRaw + 1] = { t = t, k = k, hold = math.clamp(hold, 0, 5) }
	end
	if #cleanRaw == 0 then
		return false, "Replay has no valid events."
	end
	local ok: any = sanitizeLoaded({ version = SAVE_VERSION, events = cleanRaw })
	if not ok then
		return false, "Replay could not be loaded."
	end
	minedDirty = true
	dirty = true
	pcall(Recorder.save)
	return true, string.format("Imported %d replay events.", #events)
end

function Recorder.setEnabled(value: any)
	local on: any = value == true
	if CONFIG.Recorder == nil then
		CONFIG.Recorder = { Enabled = false, MaxEvents = DEFAULT_MAX_EVENTS, MinSamples = DEFAULT_MIN_SAMPLES }
	end
	CONFIG.Recorder.Enabled = on
	if CONFIG.Brain == nil then
		CONFIG.Brain = { LearnFromMe = on }
	else
		CONFIG.Brain.LearnFromMe = on
	end
	if not on then
		active = {}
	end
	return on
end

function Recorder.isEnabled()
	local cfg: any = CONFIG.Recorder
	return cfg ~= nil and cfg.Enabled == true
end

function Recorder.isRecording()
	return canRecord()
end

function Recorder.start()
	if started then
		return
	end
	started = true
	lastSaveAt = os.clock()
	Recorder.load()
	beganConn = UIS.InputBegan:Connect(onBegan)
	endedConn = UIS.InputEnded:Connect(onEnded)
	heartbeatConn = SSF.Services.RunService.Heartbeat:Connect(function()
		if not dirty or saving then
			return
		end
		local now: any = os.clock()
		if now - lastSaveAt < 2.5 then
			return
		end
		Recorder.save()
	end)
end

function Recorder.stop()
	if beganConn ~= nil then
		beganConn:Disconnect()
		beganConn = nil
	end
	if endedConn ~= nil then
		endedConn:Disconnect()
		endedConn = nil
	end
	if heartbeatConn ~= nil then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if started and dirty then
		Recorder.save()
	end
	started = false
	active = {}
end

function Recorder.destroy()
	Recorder.stop()
end

SSF.Recorder = Recorder
end

-- module: autoblock.luau
do
-- AutoBlock: humanized auto block for SigmaAndSkibidi Fights, adapted from M1AutoBlock by Ayer (@aristooey), MIT with attribution.
local AutoBlock: any = {}
local Human: any = SSF.Humanize

local running: any = false
local generation: any = 0
local pendingReactions: any = {}
local blockedAttacker: any = nil
local observedEnabled: any = false
local syncConnection: RBXScriptConnection? = nil
local stats: any = {
    blocks = 0,
    reactions = 0,
    lastReactionMs = 0,
    lastKind = "none",
}


local NETWORK_FLAGS: any = {
    {name = "S2PhysicsSenderRate", value = "2147483647", default = nil :: string?},
    {name = "DataSenderRate", value = "240", default = nil :: string?},
    {name = "PhysicsSenderMaxBandwidthBps", value = "2147483647", default = nil :: string?},
}

for _, flag in NETWORK_FLAGS do
    local read, current = pcall(getfflag, flag.name)
    flag.default = read and current ~= nil and tostring(current) or nil
end


local lastPing: any = 0
local pingItem: any = (Stats :: any).PerformanceStats and (Stats :: any).PerformanceStats.Ping

local pingMilliseconds: any

pingMilliseconds = function()
    if pingItem then
        local read, value = pcall(pingItem.GetValue, pingItem)
        if read then
            lastPing = tonumber(value) or lastPing
        end
    end
    return lastPing
end

pingMilliseconds()

local flat: any

flat = function(vector: any)
    return Vector3.new(vector.X, 0, vector.Z)
end

local rootOf: any

rootOf = function(character: any)
    return character and character:FindFirstChild("HumanoidRootPart")
end


local MARGIN: any = 0
local HOLD_PADDING: any = 0.1
local OPEN_PADDING: any = 0.08
local LAG: any = 0.1
local COUNTER_TURN: any = 0.35
local AIM_LEAD_JITTER: any = 0.04


local moveData: any = {
    placeId = 10449761463,
    placeVersion = 17652,
    measured = "2026-11-21",
    windupJitter = 0.017,

    uppercut = {animation = "rbxassetid://10503381238", length = 1.000, windup = 0.350},

    dash = {
        animation = "rbxassetid://10479335397",
        length = 0.733,
        windup = 0.440,
        hold = 1.100,
        forwardMin = 0.0,
        forwardMax = 30.0,
        facing = 45,
        decide = 0.75,
    },

    consecutivePunches = {
        animation = "rbxassetid://10466974800",
        length = 1.833,
        windup = 0,
        forward = 10.0,
        side = 4.33,
        endAttribute = "LastCleanup",
        active = 1.4,
        minimum = 0.15,
        cap = 2.0,
    },

    dashAssist = {window = 0.6, close = 28},

    closeSnap = {extra = 6, angle = 135},

    dashAnimations = {["rbxassetid://10479335397"] = true},

    boxes = {
        forward = 7.5,
        side = 4.42,
        characters = {
            Bald = {back = 1.48},
            Cyborg = {back = 1.18, forwardByNumber = {[4] = 15.0}},
            Ninja = {back = 2.01},
            Batter = {back = 2.5},
            Esper = {back = 1.5},
            Blade = {back = 1.46},
            Purple = {back = 1.79},
            Zombie = {
                Axe = {back = 1.48},
                Deagles = {back = 1.75, forwardByNumber = {[4] = 11.84}},
            },
            KJ = {back = 1.5},
            Tech = {back = 1.54},
        },
    },

    characters = {
        Bald = {
            {animation = "rbxassetid://10469493270", length = 0.433, windup = 0.183},
            {animation = "rbxassetid://10469630950", length = 0.413, windup = 0.150},
            {animation = "rbxassetid://10469639222", length = 0.493, windup = 0.233},
            {animation = "rbxassetid://10469643643", length = 0.433, windup = 0.183},
        },
        Cyborg = {
            {animation = "rbxassetid://13491635433", length = 0.456, windup = 0.184},
            {animation = "rbxassetid://13296577783", length = 0.556, windup = 0.250},
            {animation = "rbxassetid://13295919399", length = 0.678, windup = 0.267},
            {animation = "rbxassetid://13295936866", length = 0.944, windup = 0.297},
        },
        Ninja = {
            {animation = "rbxassetid://13370310513", length = 0.475, windup = 0.234},
            {animation = "rbxassetid://13390230973", length = 0.570, windup = 0.184},
            {animation = "rbxassetid://13378751717", length = 0.545, windup = 0.233},
            {animation = "rbxassetid://13378708199", length = 0.377, windup = 0.200},
        },
        Batter = {
            {animation = "rbxassetid://14004222985", length = 0.400, windup = 0.217},
            {animation = "rbxassetid://13997092940", length = 0.520, windup = 0.300},
            {animation = "rbxassetid://14001963401", length = 0.853, windup = 0.317},
            {animation = "rbxassetid://14136436157", length = 0.640, windup = 0.367},
        },
        Esper = {
            {animation = "rbxassetid://16515503507", length = 0.500, windup = 0.150},
            {animation = "rbxassetid://16515520431", length = 0.500, windup = 0.150},
            {animation = "rbxassetid://16515448089", length = 0.567, windup = 0.233},
            {animation = "rbxassetid://16552234590", length = 0.567, windup = 0.183},
        },
        Blade = {
            {animation = "rbxassetid://15259161390", length = 0.573, windup = 0.234},
            {animation = "rbxassetid://15240216931", length = 0.590, windup = 0.183},
            {animation = "rbxassetid://15240176873", length = 0.627, windup = 0.283},
            {animation = "rbxassetid://15162694192", length = 0.680, windup = 0.233},
        },
        Purple = {
            {animation = "rbxassetid://17889458563", length = 0.467, windup = 0.183},
            {animation = "rbxassetid://17889461810", length = 0.433, windup = 0.150},
            {animation = "rbxassetid://17889471098", length = 0.667, windup = 0.217},
            {animation = "rbxassetid://17889290569", length = 0.417, windup = 0.183},
        },
        Zombie = {
            {weapon = "Axe", animation = "rbxassetid://125361499827663", length = 0.483, windup = 0.200},
            {weapon = "Axe", animation = "rbxassetid://105701432344953", length = 0.517, windup = 0.200},
            {weapon = "Axe", animation = "rbxassetid://104293439261333", length = 0.567, windup = 0.233},
            {weapon = "Axe", animation = "rbxassetid://114460992057353", length = 0.883, windup = 0.283},
            {weapon = "Deagles", animation = "rbxassetid://111644455066361", length = 0.667, windup = 0.216},
            {weapon = "Deagles", animation = "rbxassetid://112778933066374", length = 0.533, windup = 0.200},
            {weapon = "Deagles", animation = "rbxassetid://80488470577181", length = 0.633, windup = 0.250},
            {weapon = "Deagles", animation = "rbxassetid://117726521294150", length = 0.900, windup = 0.283},
        },
        KJ = {
            {animation = "rbxassetid://17325510002", length = 0.433, windup = 0.133},
            {animation = "rbxassetid://17325513870", length = 0.467, windup = 0.133},
            {animation = "rbxassetid://17325522388", length = 0.444, windup = 0.099},
            {animation = "rbxassetid://17325537719", length = 0.689, windup = 0.167},
        },
        Tech = {
            {animation = "rbxassetid://123005629431309", length = 0.433, windup = 0.183},
            {animation = "rbxassetid://100059874351664", length = 0.417, windup = 0.150},
            {animation = "rbxassetid://104895379416342", length = 0.500, windup = 0.217},
            {animation = "rbxassetid://134775406437626", length = 0.500, windup = 0.233},
        },
    },
}


local moves: any = {}
local byAnimation: any = {}

local addMove: any

addMove = function(move: any)
    byAnimation[move.animation] = move
end

local boxFor: any

boxFor = function(character: any, weapon: any, number: any)
    local entry: any = moveData.boxes.characters[character]
    entry = weapon and entry[weapon] or entry
    return {
        forward = entry.forwardByNumber and entry.forwardByNumber[number] or moveData.boxes.forward,
        back = entry.back,
        side = moveData.boxes.side,
    }
end

for character, entries in moveData.characters do
    local counts: any = {}
    for _, entry in entries do
        local weapon: any = entry.weapon or ""
        counts[weapon] = (counts[weapon] or 0) + 1
        addMove({
            kind = "m1",
            character = character,
            weapon = entry.weapon,
            number = counts[weapon],
            animation = entry.animation,
            windup = entry.windup,
            box = boxFor(character, entry.weapon, counts[weapon]),
        })
    end
end

local widestBack: any

widestBack = function()
    local widest: any = 0
    for _, entry in moveData.boxes.characters do
        if entry.back then
            widest = math.max(widest, entry.back)
        else
            for _, weaponEntry in entry do
                widest = math.max(widest, weaponEntry.back)
            end
        end
    end
    return widest
end

addMove({
    kind = "m1",
    character = "any",
    number = 4,
    animation = moveData.uppercut.animation,
    windup = moveData.uppercut.windup,
    box = {forward = moveData.boxes.forward, back = widestBack(), side = moveData.boxes.side},
})

addMove({
    kind = "dash",
    character = "any",
    animation = moveData.dash.animation,
    windup = moveData.dash.windup,
    hold = moveData.dash.hold,
    dash = moveData.dash,
})

addMove({
    kind = "consecutivePunches",
    character = "Bald",
    animation = moveData.consecutivePunches.animation,
    windup = moveData.consecutivePunches.windup,
    hold = moveData.consecutivePunches.cap,
    box = {
        forward = moveData.consecutivePunches.forward,
        back = moveData.boxes.characters.Bald.back,
        side = moveData.consecutivePunches.side,
    },
    barrage = moveData.consecutivePunches,
})

function moves.find(animation: any)
    return byAnimation[animation]
end


local BLOCK_KEY: any = Enum.KeyCode.F

local block: any = {} :: {
    onPress: ((retry: boolean) -> ())?,
    onReacted: (() -> ())?,
    canBlock: (character: any) -> boolean,
    hold: (seconds: number) -> boolean,
    release: () -> (),
    cancel: () -> (),
    start: () -> (),
    stop: () -> (),
    isPressed: () -> boolean,
}
local pressed: any = false
local releaseAt: any = 0
local blockConnection: RBXScriptConnection? = nil

local actionCheck: any = nil
do
    local module: any = ReplicatedStorage:FindFirstChild("ActionCheck")
    local loaded: any = module and select(2, pcall(require, module))
    if type(loaded) == "table" and type(loaded.Check) == "function" then
        actionCheck = loaded
    end
end

local communicate: any

communicate = function()
    local character: any = LocalPlayer.Character
    return character and character:FindFirstChild("Communicate")
end

local userHoldsBlock: any

userHoldsBlock = function()
    return UserInputService:IsKeyDown(BLOCK_KEY) and not UserInputService:GetFocusedTextBox()
end

local canAct: any

canAct = function(character: any)
    if not actionCheck then
        return true
    end
    local ok: any = false
    local allowed: any = nil
    task.spawn(function()
        ok, allowed = pcall(actionCheck.Check, actionCheck, character, {"Block"})
    end)
    return not ok or (allowed ~= nil and allowed ~= false)
end

block.canBlock = canAct

local canRetry: any

canRetry = function(character: any)
    if not character then
        return false
    end
    if character:GetAttribute("Blocking") or userHoldsBlock() then
        return false
    end
    return canAct(character)
end

local press: any

press = function(remote: any, retry: any)
    remote:FireServer({Tick = 1, Goal = "KeyPress", Key = BLOCK_KEY, MousePos = Mouse.Hit})
    if block.onPress then
        block.onPress(retry)
    end
end

local releaseKey: any

releaseKey = function()
    pressed = false
    if userHoldsBlock() then
        return false
    end
    local remote: any = communicate()
    if remote then
        remote:FireServer({Goal = "KeyRelease", Key = BLOCK_KEY, Tick = 1})
    end
    return true
end

function block.hold(seconds: any)
    if not running or not CONFIG.AutoBlock.Enabled then
        return false
    end
    local remote: any = communicate()
    local character: any = LocalPlayer.Character
    if not (remote and character) then
        return false
    end
    releaseAt = math.max(releaseAt, os.clock() + math.max(seconds or 0, 0))
    if pressed or character:GetAttribute("Blocking") or userHoldsBlock() then
        return true
    end
    if not canAct(character) then
        return false
    end
    pressed = true
    press(remote, false)
    return true
end

local endBlock: any

endBlock = function(reacted: any)
    if releaseKey() and reacted and block.onReacted then
        block.onReacted()
    end
end

function block.release()
    if pressed then
        endBlock(true)
    end
end

function block.cancel()
    if pressed then
        endBlock()
    end
end

function block.isPressed()
    return pressed
end

local onBlockHeartbeat: any

onBlockHeartbeat = function()
    if not pressed then
        return
    end
    if not running or not CONFIG.AutoBlock.Enabled then
        block.cancel()
        return
    end
    if os.clock() >= releaseAt then
        endBlock()
        return
    end
    local remote: any = communicate()
    if remote and canRetry(LocalPlayer.Character) then
        press(remote, true)
    end
end

function block.start()
    if blockConnection then
        return
    end
    blockConnection = RunService.Heartbeat:Connect(onBlockHeartbeat)
end

function block.stop()
    if blockConnection then
        blockConnection:Disconnect()
        blockConnection = nil
    end
    if pressed then
        releaseKey()
    end
    releaseAt = 0
end


local HITBOX_PREFIX: any = "Hitbox_"
local MOTION_WINDOW: any = 0.12
local MOTION_KEEP: any = 0.4
local MIN_SPAN: any = 0.03
local MAX_TURN_RATE: any = 8
local MAX_TURN: any = 1.5

local Live: any = Workspace:WaitForChild("Live")

local threats: any = {}
local threatConnections: any = {}
local pendingThreats: any = {}
local threatHandlers: any = nil
local threatsActive: any = false
local threatEpoch: any = 0
local watcherConnections: any = {}
local watcherTokens: any = {}

local connectThreat: any

connectThreat = function(signal: any, callback: any)
    local connection: any = signal:Connect(callback)
    if not threatsActive then
        connection:Disconnect()
        return
    end
    table.insert(threatConnections, connection)
end

local watcherAlive: any

watcherAlive = function(character: any, epoch: any, token: any)
    return epoch == threatEpoch and threatsActive and watcherTokens[character] == token and character.Parent ~= nil
end

local dropWatcher: any

dropWatcher = function(character: any)
    watcherTokens[character] = nil
    local connections: any = watcherConnections[character]
    if connections then
        watcherConnections[character] = nil
        for _, connection in connections do
            connection:Disconnect()
        end
    end
end

local connectWatcher: any

connectWatcher = function(character: any, epoch: any, token: any, signal: any, callback: any)
    if not watcherAlive(character, epoch, token) then
        return
    end
    local connection: any = signal:Connect(callback)
    if not watcherAlive(character, epoch, token) then
        connection:Disconnect()
        return
    end
    local connections: any = watcherConnections[character]
    if not connections then
        connections = {}
        watcherConnections[character] = connections
    end
    table.insert(connections, connection)
end

local motion: any = {}
local dashAt: any = {}
local dashSource: any = {}
local decisions: any = {}

local FORWARD_DASH_ATTRIBUTE: any = "JustForwardDashed"

local isDashAttribute: any

isDashAttribute = function(name: any)
    return name == FORWARD_DASH_ATTRIBUTE
end

local frameYaw: any

frameYaw = function(frame: any)
    local look: any = frame.LookVector
    return math.atan2(-look.X, -look.Z)
end

local wrapAngle: any

wrapAngle = function(angle: any)
    return (angle + math.pi) % (2 * math.pi) - math.pi
end

local trackMotion: any

trackMotion = function()
    if not threatsActive then
        return
    end
    local now: any = os.clock()
    for _, model in Live:GetChildren() do
        local root: any = rootOf(model)
        if root then
            local history: any = motion[model]
            if not history then
                history = {}
                motion[model] = history
            end
            table.insert(history, {t = now, position = root.Position, yaw = frameYaw(root.CFrame)})
            while history[1] and now - history[1].t > MOTION_KEEP do
                table.remove(history, 1)
            end
        end
    end
end

local estimateMotion: any

estimateMotion = function(model: any, now: any)
    local history: any = motion[model]
    local newest: any = history and history[#history]
    if not newest then
        return Vector3.zero, 0
    end
    local oldest
    for _, sample in history do
        if now - sample.t <= MOTION_WINDOW then
            oldest = sample
            break
        end
    end
    local span: any = oldest and newest.t - oldest.t or 0
    if span < MIN_SPAN then
        return Vector3.zero, 0
    end
    local velocity: any = flat(newest.position - oldest.position) / span
    local turn: any = wrapAngle(newest.yaw - oldest.yaw) / span
    return velocity, math.clamp(turn, -MAX_TURN_RATE, MAX_TURN_RATE)
end

local fasterOf: any

fasterOf = function(measured: any, reported: any)
    return reported.Magnitude > measured.Magnitude and reported or measured
end

local predictFrame: any

predictFrame = function(root: any, velocity: any, turn: any, horizon: any)
    local angle: any = math.clamp(turn * horizon, -MAX_TURN, MAX_TURN)
    return CFrame.new(root.Position + velocity * horizon) * CFrame.Angles(0, angle, 0) * root.CFrame.Rotation
end

local inRange: any

inRange = function(minePosition: any, theirPosition: any, box: any)
    return (minePosition - theirPosition).Magnitude <= box.forward + MARGIN
end

local insideBox: any

insideBox = function(frame: any, position: any, box: any)
    local offset: any = frame:PointToObjectSpace(position)
    local forward: any = -offset.Z
    return forward >= -box.back and forward <= box.forward + MARGIN and math.abs(offset.X) <= box.side + MARGIN / 2
end

local inReachBox: any

inReachBox = function(character: any, frame: any, shift: any, box: any)
    local found: any = false
    for _, part in character:GetChildren() do
        if part:IsA("BasePart") and part.Name:sub(1, #HITBOX_PREFIX) == HITBOX_PREFIX then
            found = true
            if insideBox(frame, part.Position + shift, box) then
                return true
            end
        end
    end
    return not found and insideBox(frame, rootOf(character).Position + shift, box)
end

local reaches: any

reaches = function(character: any, frame: any, shift: any, box: any)
    if CONFIG.AutoBlock.facingCheck then
        return inReachBox(character, frame, shift, box)
    end
    return inRange(rootOf(character).Position + shift, frame.Position, box)
end

local inDashLane: any

inDashLane = function(distance: any, dash: any)
    return distance >= dash.forwardMin and distance <= dash.forwardMax + MARGIN
end

local facesToward: any

facesToward = function(frame: any, from: any, target: any, limit: any)
    local look: any = flat(frame.LookVector)
    local offset: any = flat(target - from)
    if offset.Magnitude < 0.1 or look.Magnitude < 0.1 then
        return true
    end
    return look.Unit:Dot(offset.Unit) >= math.cos(limit)
end

local dashFacesMe: any

dashFacesMe = function(threat: any, mine: any, theirs: any, now: any)
    local limit: any = math.rad(threat.move.dash.facing)
    if facesToward(theirs.CFrame, theirs.Position, mine.Position, limit) then
        return true
    end
    local horizon: any = math.max(threat.hitAt - now, 0) + LAG
    local velocity, turn = estimateMotion(threat.character, now)
    velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
    local predicted: any = predictFrame(theirs, velocity, turn, horizon)
    return facesToward(predicted, predicted.Position, mine.Position + flat(mine.AssemblyLinearVelocity) * horizon, limit)
end

local inCloseSnap: any

inCloseSnap = function(mine: any, theirs: any, box: any)
    local offset: any = flat(mine.Position - theirs.Position)
    if offset.Magnitude > box.forward + moveData.closeSnap.extra + MARGIN then
        return false
    end
    return facesToward(theirs.CFrame, theirs.Position, mine.Position, math.rad(moveData.closeSnap.angle))
end

local resolve: any

resolve = function(threat: any)
    local now: any = os.clock()
    local mine, theirs = rootOf(LocalPlayer.Character), rootOf(threat.character)
    local facingCheck: any = CONFIG.AutoBlock.facingCheck
    if threat.move.dash then
        if mine and theirs then
            local distance: any = flat(mine.Position - theirs.Position).Magnitude
            if inDashLane(distance, threat.move.dash) and (not facingCheck or dashFacesMe(threat, mine, theirs, now)) then
                threatHandlers.onThreat(threat.character, threat.move, threat.hitAt, threat.endsAt, threat.track)
                return true
            end
        end
        return now >= threat.expires
    end
    if mine and theirs then
        local horizon: any = math.max(threat.hitAt - now, 0) + LAG
        local velocity, turn = estimateMotion(threat.character, now)
        velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
        local shift: any = flat(mine.AssemblyLinearVelocity) * horizon
        local dashed: any = dashAt[threat.character]
        local box: any = threat.move.box
        local inside
        if dashed and now - dashed <= moveData.dashAssist.window then
            inside = flat(mine.Position - theirs.Position).Magnitude <= box.forward + moveData.dashAssist.close + MARGIN
        else
            inside = reaches(LocalPlayer.Character, theirs.CFrame, Vector3.zero, box)
                or reaches(LocalPlayer.Character, predictFrame(theirs, velocity, 0, horizon), shift, box)
                or reaches(LocalPlayer.Character, predictFrame(theirs, velocity, turn, horizon), shift, box)
                or (facingCheck and inCloseSnap(mine, theirs, box))
        end
        decisions[threat.character] = {
            t = now,
            inside = inside and true or false,
            distance = flat(mine.Position - theirs.Position).Magnitude,
            speed = velocity.Magnitude,
            turn = turn,
            horizon = horizon,
        }
        if inside then
            threatHandlers.onThreat(threat.character, threat.move, threat.hitAt, threat.endsAt, threat.track)
            return true
        end
    end
    return now >= threat.expires
end

local KIND_FLAGS: any = {
    m1 = "blockM1",
    dash = "blockDash",
    consecutivePunches = "blockConsecutivePunches",
}

local openDecision: any

openDecision = function(character: any, move: any, track: any)
    local c: any = CONFIG.AutoBlock
    if not (threatsActive and c.Enabled) then
        return
    end
    if not c[KIND_FLAGS[move.kind]] then
        return
    end
    local now: any = os.clock()
    local playing: any = track.Speed > 0 and track.Length / track.Speed or track.Length
    local threat: any = {
        character = character,
        move = move,
        hitAt = now + move.windup,
        endsAt = now + math.max(playing, move.windup + HOLD_PADDING, move.hold or 0),
        track = track,
        expires = now + (move.dash and move.dash.decide or move.barrage and move.barrage.active or math.max(move.windup - pingMilliseconds() / 1000 - OPEN_PADDING, 0)),
    }
    if not resolve(threat) then
        table.insert(pendingThreats, threat)
    end
end

local resolvePending: any

resolvePending = function()
    if not threatsActive then
        return
    end
    for index = #pendingThreats, 1, -1 do
        if resolve(pendingThreats[index]) then
            table.remove(pendingThreats, index)
        end
    end
end

local watchAttacker: any

watchAttacker = function(character: any, epoch: any, token: any)
    connectWatcher(character, epoch, token, character.AttributeChanged, function(name: any)
        if watcherAlive(character, epoch, token) and isDashAttribute(name) then
            dashAt[character] = os.clock()
            dashSource[character] = name
        end
    end)
    local humanoid: any = character:WaitForChild("Humanoid", 5)
    if not watcherAlive(character, epoch, token) then
        return
    end
    local animator: any = humanoid and humanoid:WaitForChild("Animator", 5)
    if not (animator and watcherAlive(character, epoch, token)) then
        return
    end
    connectWatcher(character, epoch, token, animator.AnimationPlayed, function(track: any)
        if not watcherAlive(character, epoch, token) then
            return
        end
        local animation: any = track.Animation.AnimationId
        if moveData.dashAnimations[animation] then
            dashAt[character] = os.clock()
            dashSource[character] = animation
        end
        local move: any = moves.find(animation)
        if move then
            openDecision(character, move, track)
        end
    end)
end

function threats.start(callbacks: any)
    threatHandlers = callbacks
    threatsActive = true
    threatEpoch += 1
    local epoch: any = threatEpoch
    local consider: any
    consider = function(character: any)
        if character ~= LocalPlayer.Character and character:IsA("Model") then
            dropWatcher(character)
            local token: any = {}
            watcherTokens[character] = token
            task.spawn(function()
                watchAttacker(character, epoch, token)
            end)
        end
    end
    for _, character in Live:GetChildren() do
        consider(character)
    end
    connectThreat(Live.ChildAdded, consider)
    connectThreat(Live.ChildRemoved, function(model: any)
        dropWatcher(model)
        pendingReactions[model] = nil
        motion[model] = nil
        dashAt[model] = nil
        dashSource[model] = nil
        decisions[model] = nil
    end)
    connectThreat(RunService.Heartbeat, trackMotion)
    connectThreat(RunService.Heartbeat, resolvePending)
end

function threats.stop()
    threatsActive = false
    threatEpoch += 1
    for _, connection in threatConnections do
        connection:Disconnect()
    end
    table.clear(threatConnections)
    for character in watcherConnections do
        dropWatcher(character)
    end
    table.clear(watcherConnections)
    table.clear(watcherTokens)
    table.clear(pendingThreats)
    table.clear(motion)
    table.clear(dashAt)
    table.clear(dashSource)
    table.clear(decisions)
    threatHandlers = nil
end


local reaction: any = {}
local attributeConnection: RBXScriptConnection? = nil
local characterConnection: RBXScriptConnection? = nil

local disconnectAttribute: any

disconnectAttribute = function()
    if attributeConnection then
        attributeConnection:Disconnect()
        attributeConnection = nil
    end
end

local watchReaction: any

watchReaction = function(character: any, onReaction: any)
    disconnectAttribute()
    attributeConnection = character:GetAttributeChangedSignal("BlockReact"):Connect(function()
        if math.abs(character:GetAttribute("BlockReact") or 0) > 0 then
            onReaction()
        end
    end)
end

function reaction.start(onReaction: any)
    if LocalPlayer.Character then
        watchReaction(LocalPlayer.Character, onReaction)
    end
    characterConnection = LocalPlayer.CharacterAdded:Connect(function(character: any)
        watchReaction(character, onReaction)
    end)
end

function reaction.stop()
    disconnectAttribute()
    if characterConnection then
        characterConnection:Disconnect()
        characterConnection = nil
    end
end


local target: any = {}
local expiries: any = {}

function target.add(character: any, expires: any)
    expiries[character] = math.max(expiries[character] or 0, expires)
end

function target.current()
    local mine: any = rootOf(LocalPlayer.Character)
    local now: any = os.clock()
    local nearest, nearestDistance
    for attacker, expires in expiries do
        local root: any = attacker.Parent and attacker:FindFirstChild("HumanoidRootPart")
        if expires <= now or not root then
            expiries[attacker] = nil
        elseif mine then
            local distance: any = (root.Position - mine.Position).Magnitude
            if not nearestDistance or distance < nearestDistance then
                nearest, nearestDistance = root, distance
            end
        end
    end
    return nearest
end

function target.release(character: any)
    expiries[character] = nil
end

function target.clear()
    table.clear(expiries)
end


local BINDING: any = "M1AutoBlockRotate"
local PRIORITY: any = Enum.RenderPriority.Camera.Value - 1
local MIN_OFFSET: any = 0.1
local MIN_LEAD: any = 0.1
local MAX_LEAD: any = 1
local MAX_SHIFT_RATIO: any = 0.5
local GYRO_TORQUE: any = 1e9
local GYRO_STIFFNESS: any = 2e6
local GYRO_DAMPING: any = 2e3

local rotate: any = {methods = {"BodyGyro", "Camera"}}
local constructors: any = {}
local rotateEnabled, selectedMethod = false, rotate.methods[1]
local session
local controllers

local yawOf: any

yawOf = function(direction: any)
    return math.atan2(-direction.X, -direction.Z)
end

local isCameraInput: any

isCameraInput = function(object: any)
    return type(rawget(object, "getRotation")) == "function" and type(rawget(object, "getZoomDelta")) == "function"
end

local isCameraModule: any

isCameraModule = function(object: any)
    return rawget(object, "activeMouseLockController") ~= nil and rawget(object, "cameraTypeChangedConn") ~= nil
end

local findCameraControllers: any

findCameraControllers = function()
    local found: any = {} :: {input: any, module: any}
    local scanned, objects = pcall(function()
        return getgc(true)
    end)
    for _, object in scanned and objects or {} do
        if type(object) == "table" then
            if not found.input and isCameraInput(object) then
                found.input = object
            elseif not found.module and isCameraModule(object) then
                found.module = object
            end
            if found.input and found.module then
                break
            end
        end
    end
    return found
end

local predictedPosition: any

predictedPosition = function(aim: any)
    local lead: any = math.clamp(pingMilliseconds() / 1000, MIN_LEAD, MAX_LEAD) + LAG
    if CONFIG.AutoBlock.Humanize then
        lead = math.max(MIN_LEAD, lead + Human.jitter(AIM_LEAD_JITTER))
    end
    local velocity: any = fasterOf((estimateMotion(aim.Parent, os.clock())), flat(aim.AssemblyLinearVelocity))
    local shift: any = velocity * lead
    local mine: any = rootOf(LocalPlayer.Character)
    if mine then
        local limit: any = flat(aim.Position - mine.Position).Magnitude * MAX_SHIFT_RATIO
        if shift.Magnitude > limit then
            shift = shift.Unit * limit
        end
    end
    return aim.Position + shift
end

local steering: any

steering = function(character: any)
    local root: any = rootOf(character)
    local humanoid: any = character and character:FindFirstChildOfClass("Humanoid")
    if root and humanoid and not character:FindFirstChild("Ragdoll") then
        return root, humanoid
    end
    return nil
end

local newAutoRotateLock: any

newAutoRotateLock = function()
    local locked, original
    return {
        hold = function(humanoid: any)
            if humanoid ~= locked then
                if locked then
                    locked.AutoRotate = original
                end
                locked, original = humanoid, humanoid.AutoRotate
            end
            humanoid.AutoRotate = false
        end,
        release = function()
            if locked then
                locked.AutoRotate = original
                locked = nil
            end
        end,
    }
end


function constructors.BodyGyro()
    local gyro: any = Instance.new("BodyGyro")
    gyro.Name = "M1AutoBlockGyro"
    gyro.MaxTorque = Vector3.new(0, GYRO_TORQUE, 0)
    gyro.P = GYRO_STIFFNESS
    gyro.D = GYRO_DAMPING
    local autoRotate: any = newAutoRotateLock()
    local heldRoot, heldRotation, beforePhysics

    local idle: any

    idle = function()
        heldRoot, heldRotation = nil, nil
        if beforePhysics then
            beforePhysics:Disconnect()
            beforePhysics = nil
        end
        autoRotate.release()
        gyro.Parent = nil
    end

    local holdHeading: any

    holdHeading = function(root: any, heading: any)
        heldRoot, heldRotation = root, heading.Rotation
        if not beforePhysics then
            beforePhysics = RunService.PreSimulation:Connect(function()
                if heldRoot and heldRoot.Parent then
                    heldRoot.CFrame = CFrame.new(heldRoot.Position) * heldRotation
                    heldRoot.AssemblyAngularVelocity = Vector3.zero
                end
            end)
        end
    end

    return {
        step = function(character: any, aim: any)
            local root, humanoid = steering(character)
            local offset: any = root and aim and flat(predictedPosition(aim) - root.Position)
            if not (offset and offset.Magnitude > MIN_OFFSET) then
                idle()
                return
            end
            autoRotate.hold(humanoid)
            local heading: any = CFrame.lookAt(root.Position, root.Position + offset)
            root.CFrame = heading
            root.AssemblyAngularVelocity = Vector3.zero
            gyro.Parent = root
            gyro.CFrame = heading
            holdHeading(root, heading)
        end,
        release = function()
            idle()
            gyro:Destroy()
        end,
    }
end


function constructors.Camera()
    if not (controllers and controllers.input) then
        controllers = findCameraControllers()
    end
    local input, module = controllers.input, controllers.module
    local original: any = input and input.getRotation
    local pending, locking = Vector2.zero, false

    local hook: any

    hook = function(...)
        local rotation: any = original(...)
        if typeof(rotation) ~= "Vector2" then
            return rotation
        end
        if locking then
            rotation = Vector2.new(0, rotation.Y)
        end
        rotation += pending
        pending = Vector2.zero
        return rotation
    end

    local hooked: any = input and pcall(function()
        input.getRotation = hook
    end)

    local engaged, seenLocked, stopped = false, false, false

    local shiftlockOn: any

    shiftlockOn = function()
        return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
    end

    local toggleMouseLock: any

    toggleMouseLock = function()
        local controller: any = module and module.activeMouseLockController
        if type(controller) == "table" and not controller:GetIsMouseLocked() then
            controller:OnMouseLockToggled()
        end
    end

    local holdShiftlock: any

    holdShiftlock = function()
        if not engaged then
            engaged = true
            if not shiftlockOn() then
                task.spawn(pcall, toggleMouseLock)
            end
        end
        if shiftlockOn() then
            seenLocked = true
        elseif seenLocked then
            stopped = true
        end
        return not stopped
    end

    local drop: any

    drop = function()
        locking = false
        pending = Vector2.zero
    end

    local idle: any

    idle = function()
        engaged, seenLocked, stopped = false, false, false
        drop()
    end

    local aimCamera: any

    aimCamera = function(camera: any, origin: any, point: any)
        local wanted: any = flat(point - origin)
        if wanted.Magnitude < MIN_OFFSET then
            return
        end
        local turn: any = wrapAngle(yawOf(wanted) - yawOf(camera.CFrame.LookVector))
        if hooked then
            locking = true
            pending = Vector2.new(-turn, 0)
        else
            camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, turn, 0) * camera.CFrame.Rotation
        end
    end

    return {
        step = function(character: any, aim: any)
            local camera: any = Workspace.CurrentCamera
            local root: any = steering(character)
            if not (root and aim and camera) then
                idle()
                return
            end
            if holdShiftlock() then
                aimCamera(camera, root.Position, predictedPosition(aim))
            else
                drop()
            end
        end,
        release = function()
            idle()
            if hooked and input.getRotation == hook then
                input.getRotation = original
            end
        end,
    }
end


local stopSession: any


stopSession = function()
    if session then
        RunService:UnbindFromRenderStep(BINDING)
        session.release()
        session = nil
    end
end

local stepSession: any

stepSession = function()
    if not running or not CONFIG.AutoBlock.Enabled or not CONFIG.AutoBlock.rotate then
        stopSession()
        return
    end
    if session then
        session.step(LocalPlayer.Character, target.current())
    end
end

local startSession: any

startSession = function()
    stopSession()
    local c: any = CONFIG.AutoBlock
    if not (running and c.Enabled and c.rotate and rotateEnabled) then
        return
    end
    local construct: any = constructors[selectedMethod]
    if not construct then
        return
    end
    session = construct()
    RunService:BindToRenderStep(BINDING, PRIORITY, stepSession)
end

function rotate.face(character: any, expires: any)
    local c: any = CONFIG.AutoBlock
    if running and rotateEnabled and c.Enabled and c.rotate then
        target.add(character, expires)
        stepSession()
    end
end

function rotate.release(character: any)
    target.release(character)
end

function rotate.setEnabled(value: any)
    rotateEnabled = value
    if not value then
        target.clear()
    end
    startSession()
end

function rotate.setMethod(value: any)
    selectedMethod = constructors[value] and value or rotate.methods[1]
    if rotateEnabled then
        startSession()
    end
end

function rotate.stop()
    rotateEnabled = false
    target.clear()
    stopSession()
end


local physics: any = {}
local applied: any = false

function physics.start()
    if applied then
        return
    end
    applied = true
    for _, flag in NETWORK_FLAGS do
        if not pcall(setfflag, flag.name, flag.value) then
            warn("AutoBlock: could not set " .. flag.name)
        end
    end
end

function physics.stop()
    if not applied then
        return
    end
    applied = false
    for _, flag in NETWORK_FLAGS do
        if flag.default then
            pcall(setfflag, flag.name, flag.default)
        end
    end
end


local aliveCharacter: any


aliveCharacter = function()
    local character: any = LocalPlayer.Character
    if not character or not character.Parent then
        return nil
    end
    local humanoid: any = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health <= 0 then
        return nil
    end
    return character
end

local autoM1: any = {}

function autoM1.remember(attacker: any)
    blockedAttacker = attacker
end

local counterRange: any

counterRange = function()
    local c: any = CONFIG.AutoBlock
    local a: any = tonumber(c.CounterDelayMin) or 0
    local b: any = tonumber(c.CounterDelayMax) or 0
    local lo, hi = math.min(a, b), math.max(a, b)
    return math.max(lo, 0), math.max(hi, 0)
end

function autoM1.react()
    local attacker: any = blockedAttacker
    blockedAttacker = nil
    local c: any = CONFIG.AutoBlock
    if not (running and c.Enabled and c.autoM1 and attacker) then
        return
    end
    local brainMod: any = rawget(SSF, "Brain")
    if type(brainMod) == "table" and type(brainMod.isBusy) == "function" and brainMod.isBusy() then
        return
    end
    local owner: any = aliveCharacter()
    if not owner then
        return
    end
    local token: any = generation
    local lo, hi = counterRange()
    local delay: any = c.Humanize and Human.range(lo, hi) or 0
    task.delay(delay, function()
        if token ~= generation or not running then
            return
        end
        local cc: any = CONFIG.AutoBlock
        if not (cc.Enabled and cc.autoM1) then
            return
        end
        local brainNow: any = rawget(SSF, "Brain")
        if type(brainNow) == "table" and type(brainNow.isBusy) == "function" and brainNow.isBusy() then
            return
        end
        if LocalPlayer.Character ~= owner or not owner.Parent then
            return
        end
        local ownerHumanoid: any = owner:FindFirstChildOfClass("Humanoid")
        if ownerHumanoid and ownerHumanoid.Health <= 0 then
            return
        end
        if not attacker.Parent then
            return
        end
        local attackerHumanoid: any = attacker:FindFirstChildOfClass("Humanoid")
        if attackerHumanoid and attackerHumanoid.Health <= 0 then
            return
        end
        local remote: any = communicate()
        if not remote then
            return
        end
        local turned, failure = pcall(rotate.face, attacker, os.clock() + COUNTER_TURN)
        if not turned then
            warn("AutoBlock: counter rotation failed (" .. tostring(failure) .. ")")
        end
        remote:FireServer({Tick = 1, Goal = "LeftClick", MousePos = Mouse.Hit})
        local hold: any = cc.Humanize and Human.range(0.035, 0.075) or 0.05
        task.delay(hold, function()
            if token ~= generation or not running then
                return
            end
            if not CONFIG.AutoBlock.Enabled then
                return
            end
            if LocalPlayer.Character ~= owner or not owner.Parent then
                return
            end
            local humanoid: any = owner:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health <= 0 then
                return
            end
            local current: any = communicate()
            if current then
                current:FireServer({Tick = 1, Goal = "LeftClickRelease"})
            end
        end)
    end)
end


local INTERRUPT_TOLERANCE: any = 0.08
local interrupts: any = {}
local holds: any = {}
local holdConnections: any = {}

local dropHold: any

dropHold = function(token: any)
    holds[token] = nil
    local connection: any = holdConnections[token]
    if connection then
        holdConnections[token] = nil
        connection:Disconnect()
    end
end

local pruneHolds: any

pruneHolds = function(now: any)
    for token, endsAt in holds do
        if endsAt <= now then
            dropHold(token)
        end
    end
end

local holdsRemain: any

holdsRemain = function()
    local now: any = os.clock()
    for token, endsAt in holds do
        if endsAt <= now then
            dropHold(token)
        else
            return true
        end
    end
    return false
end

function interrupts.watch(track: any, endsAt: any)
    if not track then
        return
    end
    pruneHolds(os.clock())
    local token: any = {}
    holds[token] = endsAt
    local startedAt: any = os.clock()
    local expected: any = track.Length / math.max(track.Speed, 0.01)
    local gen: any = generation
    local connection: any = track.Stopped:Once(function()
        if gen ~= generation then
            return
        end
        holds[token] = nil
        holdConnections[token] = nil
        if os.clock() - startedAt < expected - INTERRUPT_TOLERANCE and not holdsRemain() then
            block.cancel()
        end
    end)
    if gen == generation then
        holdConnections[token] = connection
    end
end

function interrupts.clear()
    for _, connection in holdConnections do
        connection:Disconnect()
    end
    table.clear(holdConnections)
    table.clear(holds)
end


local consecutivePunches: any = {}
local followers: any = {}

function consecutivePunches.unfollow(character: any)
    local connections: any = followers[character]
    if not connections then
        return
    end
    followers[character] = nil
    for _, connection in connections do
        connection:Disconnect()
    end
end

function consecutivePunches.active()
    return next(followers) ~= nil
end

function consecutivePunches.follow(character: any, barrage: any, track: any, notBefore: any, lifetime: any)
    consecutivePunches.unfollow(character)
    local connections: any = {}
    followers[character] = connections
    local gen: any = generation
    local finish: any
    finish = function()
        if gen ~= generation or followers[character] ~= connections then
            return
        end
        consecutivePunches.unfollow(character)
        rotate.release(character)
        block.release()
    end
    table.insert(connections, character:GetAttributeChangedSignal(barrage.endAttribute):Connect(function()
        if os.clock() >= notBefore then
            finish()
        end
    end))
    table.insert(connections, track.Stopped:Once(finish))
    task.delay(lifetime + HOLD_PADDING, function()
        if gen == generation and followers[character] == connections then
            consecutivePunches.unfollow(character)
        end
    end)
end

function consecutivePunches.stop()
    for character in followers do
        consecutivePunches.unfollow(character)
    end
end


local stopFollowers: any


stopFollowers = function()
    consecutivePunches.stop()
end

local applyReaction: any

applyReaction = function(record: any)
    local character: any = record.character
    if pendingReactions[character] ~= record then
        return
    end
    pendingReactions[character] = nil
    if record.token ~= generation or not running then
        return
    end
    local c: any = CONFIG.AutoBlock
    if not c.Enabled then
        return
    end
    local me: any = aliveCharacter()
    if not me then
        return
    end
    local now: any = os.clock()
    local holdSeconds: any = record.endsAt - now
    if c.Humanize then
        local jitterAmount: any = math.max(tonumber(c.HoldJitter) or 0, 0)
        holdSeconds += Human.jitter(jitterAmount) + Human.range(0.005, 0.025)
    end
    holdSeconds = math.max(0.04, holdSeconds)
    local move: any = record.move
    local held: any = block.hold(holdSeconds)
    stats.reactions += 1
    stats.lastReactionMs = math.floor(math.max(0, now - record.detectedAt) * 1000 + 0.5)
    stats.lastKind = move.kind or "unknown"
    if held then
        stats.blocks += 1
        autoM1.remember(character)
    end
    if move.barrage then
        consecutivePunches.follow(character, move.barrage, record.track, now + move.barrage.minimum, record.endsAt - now)
    end
    if not move.barrage then
        interrupts.watch(record.track, record.endsAt)
    end
    local hook: any = AutoBlock.onBlocked
    if held and hook then
        pcall(hook, character, move)
    end
end

local onThreat: any

onThreat = function(character: any, move: any, hitAt: any, endsAt: any, track: any)
    local c: any = CONFIG.AutoBlock
    if not (running and c.Enabled) then
        return
    end
    local me: any = aliveCharacter()
    if not me then
        return
    end
    local now: any = Human.now()
    local delay: any = 0
    if not block.isPressed() and c.Humanize then
        delay = Human.reactionDelay(c.ReactionMin, c.ReactionMax, {
            slowChance = c.SlowChance,
            slowExtra = c.SlowExtraMax,
            scale = c.rescale,
        })
    end
    delay = tonumber(delay) or 0
    if delay < 0 then
        delay = 0
    end
    local limit: any = math.max(0, hitAt - now - 0.015)
    if delay > limit then
        delay = limit
    end
    local handler: any = AutoBlock.onIncoming
    if handler then
        local ok, handled = pcall(handler, character, move, hitAt, endsAt, track, delay)
        if ok and handled == true then
            pendingReactions[character] = nil
            block.cancel()
            return
        end
    end
    if not block.canBlock(me) then
        return
    end
    local turned, failure = pcall(rotate.face, character, (move.dash or move.barrage) and endsAt or hitAt + HOLD_PADDING)
    if not turned then
        warn("AutoBlock: rotation failed (" .. tostring(failure) .. ")")
    end
    if c.Humanize and Human.chance(c.MissChance) then
        return
    end
    local active: any = pendingReactions[character]
    if active then
        active.endsAt = math.max(active.endsAt, endsAt)
        active.hitAt = math.max(active.hitAt, hitAt)
        active.move = move
        active.track = track
        if block.isPressed() then
            applyReaction(active)
        end
        return
    end
    local record: any = {
        token = generation,
        character = character,
        move = move,
        hitAt = hitAt,
        endsAt = endsAt,
        track = track,
        detectedAt = now,
    }
    pendingReactions[character] = record
    if delay <= 0 then
        applyReaction(record)
    else
        task.delay(delay, function()
            applyReaction(record)
        end)
    end
end

local onReaction: any

onReaction = function()
    if not running or not CONFIG.AutoBlock.Enabled then
        return
    end
    if consecutivePunches.active() then
        return
    end
    block.release()
end


local suspend: any


suspend = function()
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    interrupts.clear()
    stopFollowers()
    block.cancel()
    rotate.setEnabled(false)
    physics.stop()
end

local resolveRotateMethod: any

resolveRotateMethod = function(value: any)
    return constructors[value] and value or rotate.methods[1]
end

local applyRuntimeState: any

applyRuntimeState = function()
    if not running then
        return
    end
    local c: any = CONFIG.AutoBlock
    local enabled: any = c.Enabled and true or false
    if enabled ~= observedEnabled then
        observedEnabled = enabled
        if not enabled then
            suspend()
        end
    end
    if not enabled then
        physics.stop()
        if rotateEnabled then
            rotate.setEnabled(false)
        end
        return
    end
    physics.start()
    local wantMethod: any = resolveRotateMethod(c.rotateMethod)
    if selectedMethod ~= wantMethod then
        rotate.setMethod(wantMethod)
    end
    local wantRotate: any = c.rotate and true or false
    if rotateEnabled ~= wantRotate or (wantRotate and not session) then
        rotate.setEnabled(wantRotate)
    end
end

function AutoBlock.start()
    if running then
        return
    end
    AutoBlock.config = CONFIG.AutoBlock
    running = true
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    interrupts.clear()
    stopFollowers()
    rotate.stop()
    observedEnabled = CONFIG.AutoBlock.Enabled and true or false
    syncConnection = RunService.Heartbeat:Connect(function()
        applyRuntimeState()
    end)
    applyRuntimeState()
    threats.start({onThreat = onThreat})
    reaction.start(onReaction)
    block.start()
end

function AutoBlock.stop()
    if not running then
        return
    end
    running = false
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    observedEnabled = false
    if syncConnection then
        syncConnection:Disconnect()
        syncConnection = nil
    end
    threats.stop()
    reaction.stop()
    stopFollowers()
    interrupts.clear()
    block.stop()
    rotate.stop()
    physics.stop()
end

function AutoBlock.setEnabled(value: any)
    local on: any = value and true or false
    AutoBlock.config = CONFIG.AutoBlock
    CONFIG.AutoBlock.Enabled = on
    if on and not running then
        AutoBlock.start()
        return
    end
    if running then
        applyRuntimeState()
    elseif not on then
        physics.stop()
    end
end

function AutoBlock.isEnabled()
    return CONFIG.AutoBlock.Enabled == true
end

function AutoBlock.setHumanize(value: any)
    CONFIG.AutoBlock.Humanize = value and true or false
end

function AutoBlock.getStats()
    return {
        blocks = stats.blocks,
        reactions = stats.reactions,
        lastReactionMs = stats.lastReactionMs,
        lastKind = stats.lastKind,
    }
end


block.onReacted = autoM1.react

AutoBlock.config = CONFIG.AutoBlock
AutoBlock.block = block
AutoBlock.rotate = rotate
AutoBlock.moves = moves
AutoBlock.physics = physics
AutoBlock.dashAt = dashAt
AutoBlock.dashSource = dashSource
AutoBlock.decisions = decisions
AutoBlock.onBlocked = nil
AutoBlock.onIncoming = nil

SSF.AutoBlock = AutoBlock
end

-- module: brain.luau
do
-- Brain: perception-driven Strongest Hero fight AI
local Brain: any = {}

Brain.onUpdate = nil

local Humanizer: any = SSF.Humanize
local World: any = SSF.World
local Input: any = SSF.Input
local Recorder: any = SSF.Recorder

local FOLDER: any = "SigmaAndSkibidiFights"
local SAVE_PATH: any = FOLDER .. "/brain_v3.json"
local LEGACY_PATH: any = FOLDER .. "/brain_v2.json"
local UPDATE_INTERVAL: any = 0.52
local UNTRUSTED_BONUS: any = 0.05
local MAX_CONTEXTS: any = 256
local MAX_TRAIL: any = 8
local TAIL_WINDOW: any = 1.35
local STRIKE_RANGE: any = 5.6
local FWD_DASH_MIN: any = 12.0
local FWD_DASH_LEAD: any = 0.11
local STRIKE_GAP_MIN: any = 0.37
local STRIKE_GAP_MAX: any = 0.42
local STRIKE_RETRIES: any = 2
local HOOK_RANGE: any = 10.5
local SIDE_CATCH_RANGE: any = 12.0
local ORBIT_RADIUS: any = 6.2

local W: any = Enum.KeyCode.W
local A: any = Enum.KeyCode.A
local S: any = Enum.KeyCode.S
local D: any = Enum.KeyCode.D
local Q: any = Enum.KeyCode.Q
local SPACE: any = Enum.KeyCode.Space
local ULT_G: any = Enum.KeyCode.G
local ULT_R: any = Enum.KeyCode.R
local ULT_ONE: any = Enum.KeyCode.One
local ULT_TWO: any = Enum.KeyCode.Two
local ULT_THREE: any = Enum.KeyCode.Three

local MOVE_SET: any = {
	[W] = true,
	[A] = true,
	[S] = true,
	[D] = true,
}

local ULT_KEYS: any = { "Death Counter", "Table Flip", "Serious Punch", "Omni Directional Punch" }

local SKILL_DATA: any = {
	NormalPunch = { key = Enum.KeyCode.One, cd = 20.0, timeout = 0.5, range = STRIKE_RANGE + 0.65, afterMin = 0.04, afterMax = 0.08, holdMin = 0.03, holdMax = 0.05 },
	ConsecutivePunches = { key = Enum.KeyCode.Two, cd = 15.0, timeout = 0.36, range = STRIKE_RANGE + 0.55, afterMin = 0.015, afterMax = 0.028, holdMin = 0.14, holdMax = 0.19 },
	Shove = { key = Enum.KeyCode.Three, cd = 10.0, timeout = 0.3, range = STRIKE_RANGE + 0.55, afterMin = 0.025, afterMax = 0.045, holdMin = 0.03, holdMax = 0.05 },
	Uppercut = { key = Enum.KeyCode.Four, cd = 20.0, timeout = 0.36, range = STRIKE_RANGE + 0.6, afterMin = 0.012, afterMax = 0.022, holdMin = 0.03, holdMax = 0.05 },
}

local PLAN_CATEGORIES: any = {
	forward_dash = { "dashes" },
	side_catch = { "sideDashes", "dashes" },
	side_evade = { "sideDashes" },
	hook_dash = { "sideDashes", "dashes" },
	m1_chain_3 = { "combos" },
	m1_3_normal = { "combos", "normalPunch" },
	m1_2_cp_m1_np = { "combos", "consecutivePunches", "normalPunch" },
	cp_uppercut_normal = { "combos", "consecutivePunches", "uppercut", "normalPunch" },
	uppercut_normal = { "combos", "uppercut", "normalPunch" },
	m1_3_shove = { "combos", "shove" },
	m1_3_cp = { "combos", "consecutivePunches" },
	downslam_cp = { "combos", "consecutivePunches" },
	uppercut_catch_shove = { "combos", "uppercut", "shove" },
	shove_first = { "combos", "shove" },
	punish_chain = { "combos" },
	wake_punish = { "combos" },
	shove_poke = { "shove" },
	normal_punch_poke = { "normalPunch" },
	consecutive_punches = { "consecutivePunches" },
}

local UTILITY_PLANS: any = {
	strafe_guard = true,
	retreat_guard = true,
	bait_guard = true,
}

local ATTACK_ROLES: any = {
	m1 = true,
	combo = true,
	skill = true,
	dash = true,
	counter = true,
	punish = true,
}

local flat: any

flat = function(vector: any)
	return Vector3.new(vector.X, 0, vector.Z)
end

local nowFn: any

nowFn = function()
	if Humanizer ~= nil and Humanizer.now ~= nil then
		return Humanizer.now()
	end
	return os.clock()
end

local humanizeOn: any

humanizeOn = function()
	local brainCfg: any = CONFIG.Brain
	return brainCfg == nil or brainCfg.Humanize ~= false
end

local hRange: any

hRange = function(a: any, b: any)
	a = tonumber(a) or 0
	b = tonumber(b) or a
	if b < a then
		b = a
	end
	if Humanizer ~= nil and humanizeOn() then
		return Humanizer.range(a, b)
	end
	return (a + b) * 0.5
end

local hHold: any

hHold = function(a: any, b: any)
	a = tonumber(a) or 0.07
	b = tonumber(b) or a
	if b < a then
		b = a
	end
	if Humanizer ~= nil and humanizeOn() and Humanizer.holdTime ~= nil then
		return Humanizer.holdTime(a, b)
	end
	return (a + b) * 0.5
end

local hChance: any

hChance = function(p: any)
	if Humanizer ~= nil and humanizeOn() then
		return Humanizer.chance(p)
	end
	return math.random() < p
end

local hRng: any

hRng = function()
	if Humanizer ~= nil and humanizeOn() then
		return Humanizer.rng()
	end
	return math.random()
end

local NUMERIC_STATS: any = {
	"fights", "wins", "losses", "kills", "deaths",
	"damageDealt", "damageTaken", "totalReward", "avgReward",
	"rewardCount", "lastReward", "updatedAt",
}

local defaultStats: any

defaultStats = function()
	return {
		fights = 0,
		wins = 0,
		losses = 0,
		kills = 0,
		deaths = 0,
		damageDealt = 0,
		damageTaken = 0,
		totalReward = 0,
		avgReward = 0,
		rewardCount = 0,
		lastPlan = "none",
		lastReward = 0,
		updatedAt = 0,
	}
end

local learned: any = { contexts = {} }
local stats: any = defaultStats()
local state: any = { started = false, training = false, gen = 0 }

local newUltRuntime: any

newUltRuntime = function(): any
	return {
		strong = {},
		strongCount = 0,
		attr = false,
		active = false,
		engaged = false,
		mode = "",
		phase = "idle",
		lockAim = false,
		buildBias = false,
		gPending = false,
		planDone = false,
		gAt = -99,
		nextGAt = 0,
		castCount = 0,
		castSkill = "",
		castAt = -99,
		targetChar = nil,
		cinematicAt = -99,
		victimChar = nil,
		victimWasTarget = nil,
		spareAttempts = 0,
		spareAt = -99,
		spareWorked = false,
		finishCounted = false,
		counterUsed = false,
		counterUntil = -99,
		counterPending = false,
		counterAt = -99,
		counterTarget = nil,
		recoverStart = 0,
		recoverUntil = 0,
		startPos = nil,
		recastAt = -99,
		rideUntil = -99,
		doneAt = -99,
		scanAt = 0,
	}
end

local ultStats: any = {
	casts = 0,
	punches = 0,
	flips = 0,
	counters = 0,
	spares = 0,
	finishes = 0,
	outcome = "none",
}

local rt: any = {
	prog = nil,
	active = nil,
	activeEntry = nil,
	trail = {},
	skillReadyAt = {},
	dashReadyAt = {},
	faceUntil = 0,
	nextM1At = 0,
	uiAcc = 0,
	inFight = false,
	winRecorded = false,
	lossRecorded = false,
	lastCombatAt = 0,
	lastSelfHealth = nil,
	lastSelfDamageAt = -99,
	wasAlive = false,
	sessionActive = false,
	tracked = {},
	enemies = {},
	lastTargetName = "none",
	lockCharacter = nil,
	stickyCharacter = nil,
	targetSignature = "",
	orbitDir = 1,
	orbitFlipAt = 0,
	critUntil = -99,
	critChar = nil,
	critAt = -99,
	critSeen = false,
	wakeChar = nil,
	wakeUntil = -99,
	evasiveUntil = -99,
	stunTrack = {},
	ult = newUltRuntime(),
}

if CONFIG.Brain.Training == nil then
	CONFIG.Brain.Training = false
end
state.training = CONFIG.Brain.Training == true

local dirty: any = false
local updatesSinceSave: any = 0
local heartbeatConn: any = nil
local renderConn: any = nil
local apm: any = nil
local lastApmLimit: any = nil

local resetSession: any

resetSession = function()
	rt.prog = nil
	rt.active = nil
	rt.activeEntry = nil
	rt.trail = {}
	rt.skillReadyAt = {}
	rt.dashReadyAt = {}
	rt.faceUntil = 0
	rt.nextM1At = 0
	rt.tracked = {}
	rt.enemies = {}
	rt.inFight = false
	rt.winRecorded = false
	rt.lossRecorded = false
	rt.lastCombatAt = 0
	rt.lastSelfHealth = nil
	rt.lastSelfDamageAt = -99
	rt.wasAlive = false
	rt.lastTargetName = "none"
	rt.lockCharacter = nil
	rt.stickyCharacter = nil
	rt.targetSignature = ""
	rt.sessionActive = false
	rt.orbitDir = 1
	rt.orbitFlipAt = 0
	rt.critUntil = -99
	rt.critChar = nil
	rt.critAt = -99
	rt.critSeen = false
	rt.wakeChar = nil
	rt.wakeUntil = -99
	rt.evasiveUntil = -99
	rt.stunTrack = {}
	rt.ult = newUltRuntime()
end

local learnedTiming: any

learnedTiming = function(name: any, minValue: any, maxValue: any)
	if CONFIG.Brain == nil then
		return nil
	end
	local learnOn: any = CONFIG.Brain.LearnFromMe == true or (CONFIG.Recorder ~= nil and CONFIG.Recorder.Enabled == true)
	if not learnOn then
		return nil
	end
	if Recorder == nil or type(Recorder.getTiming) ~= "function" then
		return nil
	end
	local ok, timing = pcall(Recorder.getTiming)
	if not ok or type(timing) ~= "table" then
		return nil
	end
	local value: any = tonumber(timing[name])
	if value == nil or value ~= value then
		return nil
	end
	return math.clamp(value, minValue, maxValue)
end
local desired: any = {}
local appliedMove: any = {}

local applyIntent: any

applyIntent = function()
	for code in pairs(desired) do
		if MOVE_SET[code] then
			Input.keyDown(code, 0.4)
			appliedMove[code] = true
		end
	end
	for code in pairs(appliedMove) do
		if not desired[code] then
			Input.keyUp(code)
			appliedMove[code] = nil
		end
	end
end

local clearIntent: any

clearIntent = function(hardStop: any)
	table.clear(desired)
	if hardStop then
		table.clear(appliedMove)
		pcall(Input.stop)
		return
	end
	for code in pairs(appliedMove) do
		Input.keyUp(code)
	end
	table.clear(appliedMove)
end

local camBasis: any

camBasis = function()
	local look: any = Vector3.new(0, 0, -1)
	local camera: any = Workspace.CurrentCamera
	if camera ~= nil then
		local l: any = flat(camera.CFrame.LookVector)
		if l.Magnitude > 0.01 then
			look = l.Unit
		end
	end
	return look, Vector3.new(-look.Z, 0, look.X)
end

local keysToward: any

keysToward = function(worldDir: any, camLook: any, camRight: any)
	local keys: any = {}
	local d: any = flat(worldDir)
	if d.Magnitude < 0.01 then
		return { W }
	end
	d = d.Unit
	local f: any = d:Dot(camLook)
	local r: any = d:Dot(camRight)
	if f >= 0.38 then
		keys[#keys + 1] = W
	elseif f <= -0.38 then
		keys[#keys + 1] = S
	end
	if r >= 0.38 then
		keys[#keys + 1] = D
	elseif r <= -0.38 then
		keys[#keys + 1] = A
	end
	if #keys == 0 then
		if math.abs(f) >= math.abs(r) then
			keys[1] = f >= 0 and W or S
		else
			keys[1] = r >= 0 and D or A
		end
	end
	return keys
end

local setWorldDir: any

setWorldDir = function(worldDir: any)
	local d: any = flat(worldDir)
	table.clear(desired)
	if d.Magnitude < 0.01 then
		applyIntent()
		return
	end
	local camLook, camRight = camBasis()
	local keys: any = keysToward(d.Unit, camLook, camRight)
	for i = 1, #keys do
		desired[keys[i]] = true
	end
	applyIntent()
end

local stopMove: any

stopMove = function()
	table.clear(desired)
	applyIntent()
end

local findRoot: any

findRoot = function(character: any)
	if character == nil then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local findHumanoid: any

findHumanoid = function(character: any)
	if character == nil then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local isDashingChar: any

isDashingChar = function(character: any, speed: any): boolean
	if speed ~= nil and speed >= 42 then
		return true
	end
	local att: any = character:GetAttribute("JustForwardDashed")
	return att == true or (type(att) == "number" and att ~= 0)
end

local meView: any

meView = function(): any
	local ch: any = LocalPlayer.Character
	if ch == nil or ch.Parent == nil then
		return nil
	end
	local root: any = findRoot(ch)
	local hum: any = findHumanoid(ch)
	if root == nil or hum == nil then
		return nil
	end
	local hp: any = tonumber(hum.Health) or 0
	if hp <= 0 then
		return nil
	end
	local velRaw: any = root.AssemblyLinearVelocity or Vector3.zero
	local vel: any = flat(velRaw)
	local look: any = flat(root.CFrame.LookVector)
	if look.Magnitude > 0.01 then
		look = look.Unit
	else
		look = Vector3.new(0, 0, -1)
	end
	local stateName: any = nil
	local ok, sv = pcall(hum.GetState, hum)
	if ok then
		stateName = sv
	end
	local airborne: any = stateName == Enum.HumanoidStateType.Jumping or stateName == Enum.HumanoidStateType.Freefall
	local maxHealth: any = tonumber(hum.MaxHealth) or 100
	return {
		character = ch,
		root = root,
		humanoid = hum,
		position = root.Position,
		velocity = vel,
		speed = vel.Magnitude,
		look = look,
		health = hp,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and math.clamp(hp / maxHealth, 0, 1) or 0,
		blocking = World.isBlocking(ch),
		stunned = World.isStunned(ch),
		dashing = vel.Magnitude >= 42,
		airborne = airborne,
		anchored = root.Anchored == true,
		walkSpeed = tonumber(hum.WalkSpeed) or 16,
	}
end

local enemyView: any

enemyView = function(ch: any): any
	if ch == nil or ch.Parent == nil then
		return nil
	end
	local root: any = findRoot(ch)
	local hum: any = findHumanoid(ch)
	if root == nil or hum == nil then
		return nil
	end
	local hp: any = tonumber(hum.Health) or 0
	if hp <= 0 then
		return nil
	end
	local myChar: any = LocalPlayer.Character
	local myRoot: any = myChar ~= nil and findRoot(myChar) or nil
	if myRoot == nil then
		return nil
	end
	local pos: any = root.Position
	local myPos: any = myRoot.Position
	local delta: any = flat(pos - myPos)
	local dist: any = delta.Magnitude
	local dir: any = dist > 0.01 and delta.Unit or Vector3.zero
	local velRaw: any = root.AssemblyLinearVelocity or Vector3.zero
	local vel: any = flat(velRaw)
	local look: any = flat(root.CFrame.LookVector)
	if look.Magnitude < 0.05 then
		look = -dir
	else
		look = look.Unit
	end
	local maxHealth: any = tonumber(hum.MaxHealth) or 0
	local speed: any = vel.Magnitude
	local stateName: any = nil
	local ok, sv = pcall(hum.GetState, hum)
	if ok then
		stateName = sv
	end
	local airborne: any = stateName == Enum.HumanoidStateType.Jumping or stateName == Enum.HumanoidStateType.Freefall
	return {
		character = ch,
		root = root,
		humanoid = hum,
		position = pos,
		flatDist = dist,
		dir = dir,
		velocity = vel,
		vertical = velRaw.Y,
		speed = speed,
		look = look,
		health = hp,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and math.clamp(hp / maxHealth, 0, 1) or 0,
		airborne = airborne or (pos.Y - myPos.Y > 2.5),
		stunned = World.isStunned(ch),
		blocked = World.isBlocking(ch),
		dashing = isDashingChar(ch, speed),
		walkSpeed = tonumber(hum.WalkSpeed) or 16,
		anchored = root.Anchored == true,
	}
end

local faceUntil: any

faceUntil = function(duration: any)
	local value: any = tonumber(duration) or 0.2
	if value > 0 then
		rt.faceUntil = math.max(rt.faceUntil, nowFn() + value)
	end
end

local alignTo: any

alignTo = function(prog: any, snap: any, maxTurn: any)
	local myChar: any = LocalPlayer.Character
	if myChar == nil then
		return
	end
	local en: any = nil
	if prog ~= nil and prog.targetChar ~= nil then
		en = enemyView(prog.targetChar)
	end
	if en == nil and rt.lockCharacter ~= nil then
		en = enemyView(rt.lockCharacter)
	end
	if en == nil then
		return
	end
	local turn: any = tonumber(maxTurn) or 6.0
	local lead: any = en.position + en.velocity * (snap and 0.055 or 0.035)
	pcall(World.rotateRootToward, myChar, lead, turn)
	local camera: any = Workspace.CurrentCamera
	if camera ~= nil then
		local root: any = findRoot(myChar)
		pcall(World.rotateCameraToward, camera, lead, turn, root ~= nil and root.Position or nil)
	end
end

local dirFlat: any

dirFlat = function(fromPos: any, toPos: any)
	local d: any = flat(toPos - fromPos)
	if d.Magnitude < 0.01 then
		return Vector3.zero
	end
	return d.Unit
end

local canUseSkills: any

canUseSkills = function(): boolean
	local f: any = CONFIG.Fights
	return f ~= nil and f.UseSkills ~= false
end

local canUseDashes: any

canUseDashes = function(): boolean
	local f: any = CONFIG.Fights
	return f ~= nil and f.UseDashes ~= false
end

local canUseSideDashes: any

canUseSideDashes = function(): boolean
	local f: any = CONFIG.Fights
	return f ~= nil and f.UseDashes ~= false and f.UseSideDashes ~= false
end

local canUseTechs: any

canUseTechs = function(): boolean
	local f: any = CONFIG.Fights
	return f ~= nil and f.UseTechs ~= false
end

local currentMoveset: any

currentMoveset = function()
	return "StrongestHero"
end

local skillCooldownOf: any

skillCooldownOf = function(name: any): number
	local data: any = SKILL_DATA[name]
	local base: any = data ~= nil and tonumber(data.cd) or 15.0
	local tableCfg: any = CONFIG.Fights and CONFIG.Fights.SkillCooldowns
	local value: any = type(tableCfg) == "table" and tonumber(tableCfg[name]) or nil
	return math.clamp(value or base, 0.5, 90)
end

local dashCooldownOf: any

dashCooldownOf = function(slot: any): number
	local f: any = CONFIG.Fights
	if slot == "Side" then
		return math.clamp(tonumber(f and f.SideDashCooldown) or 2.0, 0.2, 30)
	end
	return math.clamp(tonumber(f and f.ForwardDashCooldown) or 5.0, 0.5, 30)
end

local markSkillUsed: any

markSkillUsed = function(name: any)
	rt.skillReadyAt[name] = nowFn() + skillCooldownOf(name)
end

local markDashUsed: any

markDashUsed = function(slot: any)
	rt.dashReadyAt[slot] = nowFn() + dashCooldownOf(slot)
end

local slotReady: any

slotReady = function(name: any): boolean
	if SKILL_DATA[name] == nil then
		return false
	end
	if not canUseSkills() then
		return false
	end
	if rt.ult ~= nil and rt.ult.active == true then
		return false
	end
	return nowFn() >= (rt.skillReadyAt[name] or 0)
end

local dashReady: any

dashReady = function(slot: any): boolean
	if slot == "Side" then
		if not canUseSideDashes() then
			return false
		end
	elseif not canUseDashes() then
		return false
	end
	return nowFn() >= (rt.dashReadyAt[slot] or 0)
end

local consume: any

consume = function(cost: any): boolean
	if not humanizeOn() or apm == nil then
		return true
	end
	local ok, can = pcall(function()
		return apm:tryConsume(tonumber(cost) or 1, nowFn())
	end)
	return ok and can == true
end
local strikeStep: any

strikeStep = function(opts: any, prog: any, now: any): any
	opts = opts or {}
	local mem: any = prog.mem
	local st: any = mem.strike
	if st == nil then
		local retries: any = tonumber(opts.retries)
		if retries == nil then
			retries = STRIKE_RETRIES
		end
		st = {
			phase = "ready",
			attempt = 0,
			retries = retries,
			maxRange = tonumber(opts.range) or STRIKE_RANGE,
			gap = learnedTiming("m1Gap", 0.30, 0.65) or hRange(STRIKE_GAP_MIN, STRIKE_GAP_MAX),
			holdMin = tonumber(opts.holdMin) or 0.032,
			holdMax = tonumber(opts.holdMax) or 0.052,
			hitTimeout = tonumber(opts.hitTimeout),
			beforeWait = tonumber(opts.beforeWait),
			noSettle = opts.noSettle == true,
		}
		mem.strike = st
	end
	local me: any = meView()
	if me == nil or me.stunned then
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		if st.phase == "poll" or st.phase == "settle" then
			if st.noSettle then
				return "done"
			end
			st.phase = "settle"
			return hRange(0.012, 0.03)
		end
		if st.phase == "finish" then
			return "done"
		end
		return "abort"
	end
	if st.phase == "ready" then
		if en.flatDist > st.maxRange then
			stopMove()
			return "abort"
		end
		local nextAt: any = tonumber(rt.nextM1At) or 0
		if nextAt > now then
			return nextAt - now
		end
		stopMove()
		faceUntil(0.34)
		alignTo(prog, true)
		if st.beforeWait ~= nil and st.beforeWait > 0 then
			st.phase = "pre"
			return st.beforeWait
		end
		st.phase = "click"
		return 0
	elseif st.phase == "pre" then
		if en.flatDist > st.maxRange then
			return "abort"
		end
		alignTo(prog, true)
		st.phase = "click"
		return 0
	elseif st.phase == "click" then
		if en.flatDist > st.maxRange + 0.25 then
			return "abort"
		end
		if not consume(1) then
			return "abort"
		end
		local hp0: any = en.health
		local hold: any = hHold(st.holdMin, st.holdMax)
		local clickAt: any = now
		rt.nextM1At = clickAt + st.gap
		prog.attempted = true
		if prog.entry ~= nil then
			prog.entry.attempted = true
		end
		Input.click(hold)
		st.hp0 = hp0
		st.clickAt = clickAt
		local timeout: any = st.hitTimeout
		if timeout == nil then
			timeout = math.min(0.24, math.max(0.14, st.gap * 0.55))
		end
		st.pollUntil = now + timeout
		st.phase = "poll"
		return 0.010
	elseif st.phase == "poll" then
		if en.health <= (st.hp0 or 0) - 0.001 then
			if st.noSettle then
				st.phase = "finish"
				return hRange(0.003, 0.006)
			end
			local elapsed: any = now - (st.clickAt or now)
			st.phase = "settle"
			return math.clamp(st.gap - elapsed, 0.012, 0.22)
		end
		if now < st.pollUntil then
			return 0.010
		end
		rt.nextM1At = 0
		if st.attempt < st.retries then
			st.attempt += 1
			st.phase = "ready"
			return hRange(0.04, 0.06) + (st.attempt - 1) * 0.04
		end
		return "abort"
	elseif st.phase == "settle" or st.phase == "finish" then
		return "done"
	end
	return "abort"
end

local skillStep: any

skillStep = function(name: any, opts: any, prog: any, now: any): any
	opts = opts or {}
	local data: any = SKILL_DATA[name]
	if data == nil or not canUseSkills() then
		return "abort"
	end
	if rt.ult ~= nil and rt.ult.active == true then
		return "abort"
	end
	local mem: any = prog.mem
	local st: any = mem.skill
	if st == nil then
		st = {
			phase = "ready",
			name = name,
			maxRange = tonumber(opts.range) or tonumber(data.range) or (STRIKE_RANGE + 0.5),
			timeout = tonumber(opts.timeout) or tonumber(data.timeout) or 0.36,
			afterMin = tonumber(opts.afterMin) or tonumber(data.afterMin) or 0.015,
			afterMax = tonumber(opts.afterMax) or tonumber(data.afterMax) or 0.028,
			holdMin = tonumber(opts.holdMin) or tonumber(data.holdMin) or 0.03,
			holdMax = tonumber(opts.holdMax) or tonumber(data.holdMax) or 0.05,
			beforeWait = tonumber(opts.beforeWait),
			noSettle = opts.noSettle == true,
		}
		mem.skill = st
	end
	if now < (rt.skillReadyAt[name] or 0) then
		return "abort"
	end
	local me: any = meView()
	if me == nil or me.stunned then
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		if st.phase == "poll" or st.phase == "settle" then
			if st.noSettle then
				return "done"
			end
			st.phase = "settle"
			return hRange(st.afterMin, st.afterMax)
		end
		if st.phase == "finish" then
			return "done"
		end
		return "abort"
	end
	if st.phase == "ready" then
		if en.flatDist > st.maxRange then
			stopMove()
			return "abort"
		end
		stopMove()
		faceUntil(0.5)
		alignTo(prog, true)
		local bw: any = st.beforeWait
		if bw == nil and name == "Uppercut" then
			bw = hRange(0.004, 0.008)
		end
		if bw ~= nil and bw > 0 then
			st.phase = "pre"
			return bw
		end
		st.phase = "click"
		return 0
	elseif st.phase == "pre" then
		if en.flatDist > st.maxRange + 0.3 then
			return "abort"
		end
		alignTo(prog, true)
		st.phase = "click"
		return 0
	elseif st.phase == "click" then
		if en.flatDist > st.maxRange + 0.3 then
			return "abort"
		end
		if not consume(1) then
			return "abort"
		end
		local hold: any = hHold(st.holdMin, st.holdMax)
		Input.tapKey(data.key, hold)
		markSkillUsed(name)
		prog.attempted = true
		if prog.entry ~= nil then
			prog.entry.attempted = true
		end
		st.hp0 = en.health
		st.pollUntil = now + st.timeout
		st.phase = "poll"
		return 0.010
	elseif st.phase == "poll" then
		if en.health <= (st.hp0 or 0) - 0.001 then
			if st.noSettle then
				st.phase = "finish"
				return 0.002
			end
			st.phase = "settle"
			return hRange(st.afterMin, st.afterMax)
		end
		if now < st.pollUntil then
			return 0.010
		end
		return "abort"
	elseif st.phase == "settle" or st.phase == "finish" then
		return "done"
	end
	return "abort"
end

local dashStep: any

dashStep = function(slot: any, dir: any, prog: any, now: any): any
	if not dashReady(slot) then
		return "abort"
	end
	local me: any = meView()
	if me == nil then
		return "abort"
	end
	if me.stunned then
		stopMove()
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		stopMove()
		return "abort"
	end
	if slot == "Forward" and en.flatDist < FWD_DASH_MIN then
		stopMove()
		return "abort"
	end
	local mem: any = prog.mem
	local d: any = mem.dash
	if d == nil or d.slot ~= slot then
		d = { phase = "lead", slot = slot, dir = dir, lead = hRange(0.03, 0.05) }
		d.leadUntil = now + d.lead
		mem.dash = d
		setWorldDir(dir)
		return 0.004
	end
	if d.phase == "lead" then
		if now < d.leadUntil then
			setWorldDir(d.dir)
			return 0.004
		end
		me = meView()
		if me == nil or me.stunned then
			stopMove()
			return "abort"
		end
		en = enemyView(prog.targetChar)
		if en == nil then
			stopMove()
			return "abort"
		end
		if slot == "Forward" and en.flatDist < FWD_DASH_MIN then
			stopMove()
			return "abort"
		end
		setWorldDir(d.dir)
		if not consume(1) then
			stopMove()
			return "abort"
		end
		d.startPos = me.position
		d.beforeFwd = nil
		local ch: any = LocalPlayer.Character
		if slot == "Forward" and ch ~= nil then
			d.beforeFwd = ch:GetAttribute("JustForwardDashed")
		end
		Input.tapKey(Q, hHold(0.032, 0.05))
		d.phase = "verify"
		d.deadline = now + (slot == "Forward" and 0.26 or 0.10)
		return 0.006
	elseif d.phase == "verify" then
		local m2: any = meView()
		if m2 ~= nil then
			if slot == "Forward" then
				if m2.speed >= 42 then
					markDashUsed(slot)
					return "done"
				end
			else
				local moved: any = flat(m2.position - d.startPos).Magnitude
				if moved >= 1.5 or m2.speed >= 35 then
					markDashUsed(slot)
					return "done"
				end
			end
		end
		if slot == "Forward" then
			local ch: any = LocalPlayer.Character
			if ch ~= nil then
				local att: any = ch:GetAttribute("JustForwardDashed")
				if att ~= nil and att ~= false and att ~= d.beforeFwd then
					markDashUsed(slot)
					return "done"
				end
			end
		end
		if now < d.deadline then
			return 0.006
		end
		rt.dashReadyAt[slot] = now + 0.35
		stopMove()
		return "abort"
	end
	return "abort"
end

local afterDashStep: any

afterDashStep = function(opts: any, prog: any, now: any): any
	local mem: any = prog.mem
	local a: any = mem.after
	if a == nil then
		a = { phase = "one" }
		mem.after = a
	end
	local en: any = enemyView(prog.targetChar)
	if a.phase == "one" then
		if en == nil then
			return "abort"
		end
		if mem.strike == nil then
			if en.flatDist > STRIKE_RANGE + 0.5 then
				return "abort"
			end
			stopMove()
			faceUntil(0.42)
			alignTo(prog, true)
		end
		local res: any = strikeStep({ range = STRIKE_RANGE + 0.5, retries = 1 }, prog, now)
		if res ~= "done" then
			return res
		end
		mem.strike = nil
		a.phase = "check"
		return 0
	elseif a.phase == "check" then
		if en == nil then
			return "abort"
		end
		if en.flatDist > STRIKE_RANGE + 0.6 then
			return "abort"
		end
		if en.blocked and slotReady("NormalPunch") then
			a.phase = "punch"
			return 0
		end
		a.phase = "two"
		return 0
	elseif a.phase == "punch" then
		if en == nil then
			return "abort"
		end
		if mem.skill == nil then
			if en.flatDist > STRIKE_RANGE + 0.65 then
				return "abort"
			end
			stopMove()
			faceUntil(0.5)
			alignTo(prog, true)
		end
		local res: any = skillStep("NormalPunch", { range = STRIKE_RANGE + 0.65 }, prog, now)
		if res ~= "done" then
			return res
		end
		return "done"
	elseif a.phase == "two" then
		if en == nil then
			return "abort"
		end
		if mem.strike == nil then
			if en.flatDist > STRIKE_RANGE + 0.45 then
				return "abort"
			end
			stopMove()
			faceUntil(0.42)
			alignTo(prog, true)
		end
		local res: any = strikeStep({ range = STRIKE_RANGE + 0.45, retries = 1 }, prog, now)
		if res ~= "done" then
			return res
		end
		return "done"
	end
	return "abort"
end

local enemyPressure: any

enemyPressure = function(en: any, now: any, range: any): boolean
	if en == nil then
		return false
	end
	local limit: any = tonumber(range) or 8.5
	local d: any = tonumber(en.flatDist) or 999
	if d > limit then
		return false
	end
	if en.dashing == true then
		return true
	end
	if now - (rt.lastSelfDamageAt or -99) <= 0.65 then
		return true
	end
	local me: any = meView()
	if me == nil then
		return false
	end
	local toMe: any = flat(me.position - en.position)
	if toMe.Magnitude < 0.05 then
		return d <= 5.2
	end
	toMe = toMe.Unit
	local enemyVel: any = en.velocity or Vector3.zero
	if enemyVel:Dot(toMe) >= 15 then
		return true
	end
	if d <= 5.2 then
		local look: any = en.look
		if look ~= nil and look.Magnitude > 0.05 then
			return look.Unit:Dot(toMe) >= 0.15
		end
	end
	return false
end
local OPS: any = {}

local opSkillOpts: any

opSkillOpts = function(op: any): any
	local opts: any = {}
	if op.range ~= nil then
		opts.range = tonumber(op.range)
	end
	if op.timeout ~= nil then
		opts.timeout = tonumber(op.timeout)
	end
	if op.noSettle ~= nil then
		opts.noSettle = op.noSettle == true
	end
	if op.preMin ~= nil then
		opts.beforeWait = hRange(op.preMin, op.preMax or op.preMin)
	end
	if op.afterMin ~= nil then
		local after: any = hRange(op.afterMin, op.afterMax or op.afterMin)
		opts.afterMin = after
		opts.afterMax = after
	end
	if op.holdMin ~= nil then
		opts.holdMin = hRange(op.holdMin, op.holdMax or op.holdMin)
		opts.holdMax = opts.holdMin
	end
	return opts
end

OPS.m1 = function(op: any, prog: any, now: any): any
	local opts: any = {
		range = tonumber(op.range) or STRIKE_RANGE,
		retries = op.retries,
		noSettle = op.noSettle == true,
	}
	if prog.mem.strike == nil then
		if op.preMin ~= nil then
			opts.beforeWait = hRange(op.preMin, op.preMax or op.preMin)
		end
		if op.hitTimeout ~= nil then
			opts.hitTimeout = tonumber(op.hitTimeout)
		end
		if op.holdMin ~= nil then
			opts.holdMin = tonumber(op.holdMin)
			opts.holdMax = tonumber(op.holdMax) or opts.holdMin
		end
	end
	return strikeStep(opts, prog, now)
end

OPS.skill = function(op: any, prog: any, now: any): any
	local name: any = op.name
	if SKILL_DATA[name] == nil then
		return "abort"
	end
	local opts: any = {}
	if prog.mem.skill == nil then
		opts = opSkillOpts(op)
	end
	return skillStep(name, opts, prog, now)
end

OPS.skill_if = function(op: any, prog: any, now: any): any
	local en: any = enemyView(prog.targetChar)
	if en ~= nil then
		local ok: boolean = true
		if op.blocked ~= nil then
			ok = ok and (en.blocked == (op.blocked == true))
		end
		if op.stunned ~= nil then
			ok = ok and (en.stunned == (op.stunned == true))
		end
		if op.minDist ~= nil then
			ok = ok and en.flatDist >= tonumber(op.minDist)
		end
		if op.maxDist ~= nil then
			ok = ok and en.flatDist <= tonumber(op.maxDist)
		end
		if op.ready ~= nil then
			ok = ok and slotReady(op.ready)
		end
		if not ok then
			return "done"
		end
	elseif prog.mem.skill == nil then
		return "abort"
	end
	return OPS.skill(op, prog, now)
end

OPS.skill_any = function(op: any, prog: any, now: any): any
	local names: any = op.names
	if type(names) ~= "table" then
		return "done"
	end
	for i = 1, #names do
		local name: any = names[i]
		if SKILL_DATA[name] ~= nil and slotReady(name) then
			local opts: any = {}
			if prog.mem.skill == nil then
				opts = opSkillOpts(op)
			end
			return skillStep(name, opts, prog, now)
		end
	end
	return "done"
end

OPS.wait = function(op: any, prog: any, now: any): any
	if prog.mem.wait == nil then
		local secs: any = tonumber(op.sec)
		if secs == nil then
			if op.learned ~= nil then
				secs = learnedTiming(op.learned, tonumber(op.lmin) or 0, tonumber(op.lmax) or 2)
			end
			if secs == nil then
				secs = hRange(op.min or 0.05, op.max or op.min or 0.05)
			end
		end
		prog.mem.wait = true
		return math.max(0.001, secs)
	end
	return "done"
end

OPS.after_dash = function(op: any, prog: any, now: any): any
	return afterDashStep(op, prog, now)
end

OPS.guard = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local g: any = mem.guard
	if g == nil then
		g = { mode = op.mode or "orbit", untilAt = now + hRange(op.min or 0.22, op.max or 0.36) }
		mem.guard = g
	end
	if now >= g.untilAt then
		stopMove()
		return "done"
	end
	local en: any = enemyView(prog.targetChar)
	local me: any = meView()
	if en == nil or me == nil or me.stunned then
		stopMove()
		return "abort"
	end
	local dist: any = en.flatDist
	if g.mode == "orbit" then
		if dist <= 3.4 then
			stopMove()
			return "done"
		end
		if now >= rt.orbitFlipAt then
			rt.orbitDir = hChance(0.5) and 1 or -1
			rt.orbitFlipAt = now + hRange(0.28, 0.75)
		end
		local side: any = Vector3.new(-en.dir.Z, 0, en.dir.X) * rt.orbitDir
		local radialWeight: any = 0
		if dist < ORBIT_RADIUS then
			radialWeight = -math.clamp((ORBIT_RADIUS - dist) / 2.5, 0, 1) * 0.75
		else
			radialWeight = math.clamp((dist - ORBIT_RADIUS) / 3.5, 0, 1) * 0.55
		end
		local moveDir: any = side * 0.9 + en.dir * radialWeight
		if moveDir.Magnitude > 0.05 then
			setWorldDir(moveDir.Unit)
		else
			stopMove()
		end
		return hRange(0.012, 0.02)
	elseif g.mode == "retreat" then
		if dist > 11 then
			stopMove()
			return "done"
		end
		if not enemyPressure(en, now, 8.5) then
			stopMove()
			return "done"
		end
		setWorldDir(-en.dir)
		return hRange(0.012, 0.02)
	elseif g.mode == "bait" then
		if dist <= 4.0 or dist > 6.5 then
			stopMove()
			return "done"
		end
		if enemyPressure(en, now, 5.2) then
			setWorldDir(-en.dir)
		else
			stopMove()
		end
		return hRange(0.012, 0.02)
	end
	stopMove()
	return "done"
end

OPS.chase = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local c: any = mem.chase
	local me: any = meView()
	if me == nil or me.stunned then
		stopMove()
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		stopMove()
		return "abort"
	end
	local stopDist: any = tonumber(op.stopDist) or (STRIKE_RANGE - 0.2)
	local lead: any = tonumber(op.lead) or 0.05
	if c == nil then
		c = { untilAt = now + (tonumber(op.timeout) or 0.9) }
		mem.chase = c
	end
	if en.flatDist <= stopDist then
		stopMove()
		return "done"
	end
	if now >= c.untilAt then
		stopMove()
		if en.flatDist <= STRIKE_RANGE + 0.4 then
			return "done"
		end
		return "abort"
	end
	local d: any = flat(en.position + en.velocity * lead - me.position)
	if d.Magnitude > 0.05 then
		setWorldDir(d.Unit)
		faceUntil(0.12)
		alignTo(prog, true)
	end
	return hRange(0.008, 0.014)
end

OPS.downslam = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local d: any = mem.downslam
	if d == nil then
		if not canUseTechs() then
			return "abort"
		end
		d = { phase = "ready", jumpLead = learnedTiming("jumpToM1", 0.02, 0.11) or hRange(0.03, 0.06) }
		mem.downslam = d
	end
	local me: any = meView()
	if me == nil or me.stunned then
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		return "abort"
	end
	if d.phase == "ready" then
		if en.flatDist > STRIKE_RANGE + 0.4 then
			stopMove()
			return "abort"
		end
		local dueAt: any = tonumber(rt.nextM1At) or 0
		local jumpAt: any = dueAt - d.jumpLead
		if now < jumpAt then
			return math.max(0.004, jumpAt - now)
		end
		if en.flatDist > STRIKE_RANGE + 0.95 then
			stopMove()
			return "abort"
		end
		stopMove()
		faceUntil(0.55)
		alignTo(prog, true)
		if not consume(1) then
			return "abort"
		end
		Input.tapKey(SPACE, hHold(0.028, 0.045))
		d.phase = "air"
		return 0.004
	elseif d.phase == "air" then
		faceUntil(0.55)
		alignTo(prog, true)
		d.phase = "strike"
		return 0.001
	elseif d.phase == "strike" then
		if en.flatDist > STRIKE_RANGE + 1.15 then
			stopMove()
			return "abort"
		end
		if mem.strike == nil then
			stopMove()
			faceUntil(0.55)
			alignTo(prog, true)
		end
		local res: any = strikeStep({ range = STRIKE_RANGE + 0.9, retries = 1, hitTimeout = 0.28, holdMin = 0.032, holdMax = 0.052 }, prog, now)
		if res == "done" then
			return "done"
		end
		return res
	end
	return "abort"
end

OPS.side_to = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local s: any = mem.side
	local me: any = meView()
	if me == nil or me.stunned then
		stopMove()
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		stopMove()
		return "abort"
	end
	if s == nil then
		local dir: any = dirFlat(me.position, en.position + en.velocity * 0.08)
		if dir == Vector3.zero then
			dir = en.look
		end
		local sideSign: any = hChance(0.5) and 1 or -1
		s = {
			phase = "dash",
			stopDist = tonumber(op.stopDist) or 4.6,
			timeout = tonumber(op.timeout) or 0.26,
			dir = Vector3.new(-dir.Z, 0, dir.X) * sideSign,
		}
		mem.side = s
	end
	if s.phase == "dash" then
		local res: any = dashStep("Side", s.dir, prog, now)
		if res == "done" then
			s.phase = "home"
			s.untilAt = now + s.timeout
			return 0
		end
		return res
	elseif s.phase == "home" then
		if now >= s.untilAt then
			stopMove()
			return "done"
		end
		local e2: any = enemyView(prog.targetChar)
		local m2: any = meView()
		if e2 == nil or m2 == nil then
			stopMove()
			return "abort"
		end
		if e2.flatDist <= s.stopDist then
			stopMove()
			return "done"
		end
		local d2: any = flat(e2.position + e2.velocity * 0.06 - m2.position)
		if d2.Magnitude > 0.05 then
			setWorldDir(d2.Unit)
		end
		return hRange(0.008, 0.012)
	end
	return "abort"
end

OPS.side_evade = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local s: any = mem.evade
	local me: any = meView()
	local en: any = enemyView(prog.targetChar)
	if me == nil or me.stunned or en == nil then
		stopMove()
		return "abort"
	end
	if s == nil then
		stopMove()
		faceUntil(0.18)
		alignTo(prog, true)
		s = { phase = "aim" }
		mem.evade = s
		return hRange(0.003, 0.006)
	elseif s.phase == "aim" then
		local dir: any = dirFlat(me.position, en.position)
		if dir == Vector3.zero then
			dir = en.look
		end
		local sideSign: any = hChance(0.5) and 1 or -1
		s.dir = Vector3.new(-dir.Z, 0, dir.X) * sideSign
		s.phase = "dash"
		return 0
	elseif s.phase == "dash" then
		local res: any = dashStep("Side", s.dir, prog, now)
		if res == "done" then
			s.phase = "hold"
			s.untilAt = now + hRange(0.018, 0.03)
			return 0
		end
		return res
	elseif s.phase == "hold" then
		if now < s.untilAt then
			return 0.004
		end
		stopMove()
		return "done"
	end
	return "abort"
end

OPS.forward_dash = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local f: any = mem.fwd
	local me: any = meView()
	if me == nil or me.stunned then
		stopMove()
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		stopMove()
		return "abort"
	end
	if f == nil then
		f = { phase = "pre" }
		mem.fwd = f
	end
	if f.phase == "pre" then
		if not dashReady("Forward") then
			stopMove()
			return "abort"
		end
		if en.flatDist < FWD_DASH_MIN then
			stopMove()
			return "abort"
		end
		stopMove()
		faceUntil(0.24)
		alignTo(prog, true)
		f.phase = "lead"
		f.leadUntil = now + hRange(0.03, 0.05)
		f.dir = dirFlat(me.position, en.position + en.velocity * FWD_DASH_LEAD)
		if f.dir == Vector3.zero then
			f.dir = en.look
		end
		setWorldDir(f.dir)
		return 0.004
	elseif f.phase == "lead" then
		if en.flatDist < FWD_DASH_MIN then
			stopMove()
			return "abort"
		end
		if now < f.leadUntil then
			local dir: any = dirFlat(me.position, en.position + en.velocity * FWD_DASH_LEAD)
			if dir ~= Vector3.zero then
				f.dir = dir
			end
			setWorldDir(f.dir)
			alignTo(prog, true)
			return 0.004
		end
		setWorldDir(f.dir)
		if not consume(1) then
			stopMove()
			return "abort"
		end
		local ch: any = LocalPlayer.Character
		f.startPos = me.position
		f.beforeFwd = ch ~= nil and ch:GetAttribute("JustForwardDashed") or nil
		Input.tapKey(Q, hHold(0.032, 0.05))
		f.phase = "verify"
		f.deadline = now + 0.26
		return 0.006
	elseif f.phase == "verify" then
		local m2: any = meView()
		local dashed: any = m2 ~= nil and m2.speed >= 42
		if not dashed then
			local ch: any = LocalPlayer.Character
			if ch ~= nil then
				local att: any = ch:GetAttribute("JustForwardDashed")
				if att ~= nil and att ~= false and att ~= f.beforeFwd then
					dashed = true
				end
			end
		end
		if dashed then
			markDashUsed("Forward")
			f.phase = "ride"
			f.rideStart = now
			f.minDist = en.flatDist
			f.passed = false
			return 0.008
		end
		if now < f.deadline then
			return 0.006
		end
		rt.dashReadyAt["Forward"] = now + 0.35
		stopMove()
		return "abort"
	elseif f.phase == "ride" then
		if now - f.rideStart >= 0.42 then
			stopMove()
			f.phase = "after"
			return 0
		end
		local e2: any = enemyView(prog.targetChar)
		local m2: any = meView()
		if e2 == nil or m2 == nil then
			stopMove()
			f.phase = "after"
			return 0
		end
		local dist: any = e2.flatDist
		if dist < f.minDist then
			f.minDist = dist
		end
		if dist <= 5.2 then
			stopMove()
			f.phase = "after"
			return 0
		end
		if f.minDist < 7.5 and dist > f.minDist + 1.6 then
			f.passed = true
		end
		if f.passed and dist <= 8.5 then
			stopMove()
			f.phase = "after"
			return 0
		end
		local d2: any = flat(e2.position + e2.velocity * 0.05 - m2.position)
		if d2.Magnitude > 0.05 then
			setWorldDir(d2.Unit)
		end
		return hRange(0.008, 0.012)
	elseif f.phase == "after" then
		return afterDashStep({}, prog, now)
	end
	return "abort"
end

local hookTangent: any

hookTangent = function(m: any, e: any): any
	local off: any = flat(m.position - e.position)
	if off.Magnitude < 0.05 then
		local dir: any = dirFlat(m.position, e.position)
		if dir == Vector3.zero then
			dir = e.look
		end
		off = -dir
	end
	local t: any = Vector3.new(off.Z, 0, -off.X)
	local behindPoint: any = e.position - e.look * 2.2
	local want: any = flat(behindPoint - m.position)
	if want.Magnitude > 0.01 and t:Dot(want) < 0 then
		t = -t
	end
	if t.Magnitude < 0.01 then
		return e.look
	end
	return t.Unit
end

OPS.hook = function(op: any, prog: any, now: any): any
	local mem: any = prog.mem
	local h: any = mem.hook
	local me: any = meView()
	if me == nil or me.stunned then
		stopMove()
		return "abort"
	end
	local en: any = enemyView(prog.targetChar)
	if en == nil then
		stopMove()
		return "abort"
	end
	if h == nil then
		if not dashReady("Side") then
			stopMove()
			return "abort"
		end
		h = { phase = "lead", leadUntil = now + hRange(0.03, 0.05), maxTurn = 8.0 }
		mem.hook = h
	end
	if h.phase == "lead" then
		local t: any = hookTangent(me, en)
		setWorldDir(t)
		alignTo(prog, true, 8.0)
		if now < h.leadUntil then
			return 0.004
		end
		if not consume(1) then
			stopMove()
			return "abort"
		end
		h.startPos = me.position
		Input.tapKey(Q, hHold(0.032, 0.05))
		h.phase = "verify"
		h.deadline = now + 0.10
		return 0.006
	elseif h.phase == "verify" then
		local m2: any = meView()
		local dashed: any = false
		if m2 ~= nil then
			local moved: any = flat(m2.position - h.startPos).Magnitude
			if moved >= 1.5 or m2.speed >= 35 then
				dashed = true
			end
		end
		if dashed then
			markDashUsed("Side")
			h.phase = "orbit"
			h.orbitUntil = now + 0.85
			return 0.004
		end
		if now < h.deadline then
			return 0.006
		end
		rt.dashReadyAt["Side"] = now + 0.35
		stopMove()
		return "abort"
	elseif h.phase == "orbit" then
		if now >= h.orbitUntil then
			stopMove()
			alignTo(prog, true, 8.0)
			h.phase = "strike"
			return 0
		end
		local e2: any = enemyView(prog.targetChar)
		local m2: any = meView()
		if e2 == nil or m2 == nil then
			stopMove()
			return "abort"
		end
		local radial: any = flat(m2.position - e2.position)
		if radial.Magnitude > 0.05 then
			radial = radial.Unit
		else
			radial = -e2.look
		end
		if e2.look:Dot(radial) < -0.25 then
			stopMove()
			alignTo(prog, true, 8.0)
			h.phase = "strike"
			return 0
		end
		local t: any = hookTangent(m2, e2)
		setWorldDir(t)
		alignTo(prog, true, 8.0)
		return hRange(0.008, 0.012)
	elseif h.phase == "strike" then
		local e3: any = enemyView(prog.targetChar)
		if e3 == nil then
			return "abort"
		end
		if mem.strike == nil then
			if e3.flatDist > STRIKE_RANGE + 0.85 then
				stopMove()
				return "abort"
			end
			stopMove()
			faceUntil(0.42)
			alignTo(prog, true, h.maxTurn or 8.0)
		end
		local res: any = strikeStep({ range = tonumber(op.range) or (STRIKE_RANGE + 0.6), retries = 1 }, prog, now)
		if res == "done" then
			return "done"
		end
		return res
	end
	return "abort"
end
local PLANS: { any } = {}
local PLAN_BY_ID: { [string]: any } = {}

local extrasCall: any

extrasCall = function(name: any, ...: any): any
	local extras: any = SSF.Extras
	if type(extras) ~= "table" then
		return nil
	end
	local fn: any = extras[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, value = pcall(fn, ...)
	if not ok then
		return nil
	end
	return value
end

local practiceTargetId: any

practiceTargetId = function(): any
	local id: any = extrasCall("practiceTarget")
	if type(id) == "string" and PLAN_BY_ID[id] ~= nil then
		return id
	end
	return nil
end

local trainingFocusActive: any

trainingFocusActive = function(): boolean
	local brainCfg: any = CONFIG.Brain
	if brainCfg == nil or state.training ~= true then
		return false
	end
	return brainCfg.LearnEverything == false
end

local planFocusAllowed: any

planFocusAllowed = function(planId: any): boolean
	local brainCfg: any = CONFIG.Brain
	if brainCfg == nil or brainCfg.LearnEverything ~= false then
		return true
	end
	local categories: any = PLAN_CATEGORIES[planId]
	if categories == nil then
		return false
	end
	local trainTypes: any = brainCfg.TrainTypes
	if type(trainTypes) ~= "table" then
		return false
	end
	for _, category in ipairs(categories) do
		if trainTypes[category] == true then
			return true
		end
	end
	return false
end

local countContexts: any

countContexts = function(): number
	local total: any = 0
	for _, cxt in pairs(learned.contexts) do
		if type(cxt) == "table" then
			for _, entry in pairs(cxt) do
				if type(entry) == "table" and (tonumber(entry.n) or 0) > 0 then
					total += 1
					break
				end
			end
		end
	end
	return total
end

local recordUpdate: any

recordUpdate = function(planId: any, reward: any)
	if type(planId) ~= "string" or PLAN_BY_ID[planId] == nil then
		return
	end
	local contexts: any = learned.contexts
	local cxt: any = contexts.global
	if type(cxt) ~= "table" then
		cxt = {}
		contexts.global = cxt
	end
	local entry: any = cxt[planId]
	if type(entry) ~= "table" then
		cxt[planId] = { n = 1, mean = reward }
	else
		local n: any = (tonumber(entry.n) or 0) + 1
		local mean: any = tonumber(entry.mean) or 0
		entry.n = math.min(100000000, n)
		entry.mean = math.clamp(mean + (reward - mean) / n, -100000, 100000)
	end
end

local planMean: any

planMean = function(planId: any): (number, number)
	local cxt: any = learned.contexts.global
	if type(cxt) == "table" then
		local entry: any = cxt[planId]
		if type(entry) == "table" then
			return tonumber(entry.n) or 0, tonumber(entry.mean) or 0
		end
	end
	return 0, 0
end

local entryActive: any

entryActive = function(e: any, now: any): boolean
	if type(e) ~= "table" then
		return false
	end
	if e.endedAt == nil then
		return true
	end
	return now - e.endedAt <= TAIL_WINDOW
end

local creditDealt: any

creditDealt = function(dmg: any, now: any)
	for i = #rt.trail, 1, -1 do
		local e: any = rt.trail[i]
		if entryActive(e, now) and e.attempted then
			e.dealt += dmg
			return e
		end
	end
	return nil
end

local creditTaken: any

creditTaken = function(dmg: any, now: any)
	for i = #rt.trail, 1, -1 do
		local e: any = rt.trail[i]
		if entryActive(e, now) then
			e.taken += dmg
			return e
		end
	end
	return nil
end

local creditKill: any

creditKill = function(now: any)
	for i = #rt.trail, 1, -1 do
		local e: any = rt.trail[i]
		if entryActive(e, now) and e.attempted then
			e.kills += 1
			return e
		end
	end
	local active: any = rt.activeEntry
	if active ~= nil then
		active.kills += 1
		return active
	end
	return nil
end

local creditDeath: any

creditDeath = function(now: any)
	local active: any = rt.activeEntry
	if active ~= nil then
		active.deaths += 1
		return active
	end
	for i = #rt.trail, 1, -1 do
		local e: any = rt.trail[i]
		if entryActive(e, now) then
			e.deaths += 1
			return e
		end
	end
	return nil
end

local settleEntry: any

settleEntry = function(e: any, now: any)
	if type(e) ~= "table" or e.settled then
		return
	end
	e.settled = true
	local dealt: any = tonumber(e.dealt) or 0
	local taken: any = tonumber(e.taken) or 0
	local kills: any = tonumber(e.kills) or 0
	local deaths: any = tonumber(e.deaths) or 0
	extrasCall("notePlanSettled", e.planId, dealt, taken)
	local aggressive: any = ATTACK_ROLES[e.role] == true
	local active: any = dealt > 0 or taken > 0 or kills > 0 or deaths > 0 or (aggressive and e.attempted)
	if not active then
		return
	end
	local reward: any = dealt - 0.5 * taken + 4 * kills - 3 * deaths
	stats.totalReward += reward
	stats.rewardCount += 1
	stats.avgReward = stats.totalReward / math.max(1, stats.rewardCount)
	stats.lastReward = reward
	stats.updatedAt = os.time()
	dirty = true
	if state.training == true and (dealt > 0 or taken > 0 or e.attempted) then
		recordUpdate(e.planId, reward)
		updatesSinceSave += 1
	end
end

local settleTrail: any

settleTrail = function(now: any)
	for _, e in ipairs(rt.trail) do
		if type(e) == "table" and not e.settled then
			settleEntry(e, now)
		end
	end
	rt.trail = {}
end

local flushTrail: any

flushTrail = function(now: any)
	for i = #rt.trail, 1, -1 do
		local e: any = rt.trail[i]
		if type(e) == "table" and e.endedAt ~= nil and now - e.endedAt > TAIL_WINDOW then
			settleEntry(e, now)
			table.remove(rt.trail, i)
		end
	end
	while #rt.trail > MAX_TRAIL do
		local removed: any = false
		for i = 1, #rt.trail do
			local e: any = rt.trail[i]
			if e ~= rt.activeEntry then
				settleEntry(e, now)
				table.remove(rt.trail, i)
				removed = true
				break
			end
		end
		if not removed then
			break
		end
	end
end

local noteCombat: any

noteCombat = function(now: any)
	if not rt.inFight then
		rt.inFight = true
		rt.winRecorded = false
		rt.lossRecorded = false
		stats.fights += 1
		dirty = true
	end
	rt.lastCombatAt = now
end

local registerKill: any

registerKill = function(now: any)
	stats.kills += 1
	creditKill(now)
	if not rt.inFight then
		rt.inFight = true
		rt.lossRecorded = false
		stats.fights += 1
	end
	if not rt.winRecorded then
		stats.wins += 1
		rt.winRecorded = true
	end
	rt.lastCombatAt = now
	dirty = true
end

local finishProg: any

finishProg = function(now: any)
	local prog: any = rt.prog
	if prog ~= nil then
		local e: any = prog.entry
		if e ~= nil and e.endedAt == nil then
			e.endedAt = now
		end
		if rt.activeEntry == e then
			rt.activeEntry = nil
		end
	end
	rt.prog = nil
	rt.active = nil
	rt.faceUntil = 0
	clearIntent(false)
end

local cancelProg: any

cancelProg = function(now: any, releaseKeys: any)
	state.gen += 1
	finishProg(now)
	if releaseKeys then
		clearIntent(true)
	end
end

local launchProg: any

launchProg = function(def: any, target: any, now: any): boolean
	if rt.prog ~= nil then
		return false
	end
	if type(def.ops) ~= "table" or #def.ops == 0 then
		return false
	end
	state.gen += 1
	rt.active = def
	stats.lastPlan = def.id
	extrasCall("notePlanLaunched", def.id)
	local entry: any = {
		planId = def.id,
		ctxKey = "global",
		at = now,
		endedAt = nil,
		attempted = false,
		dealt = 0,
		taken = 0,
		kills = 0,
		deaths = 0,
		role = def.role,
		maxTime = def.maxTime or 3.4,
	}
	rt.trail[#rt.trail + 1] = entry
	rt.activeEntry = entry
	if #rt.trail > MAX_TRAIL then
		local evicted: any = table.remove(rt.trail, 1)
		if evicted ~= nil and evicted ~= rt.activeEntry then
			settleEntry(evicted, now)
		end
	end
	local maxTime: any = tonumber(def.maxTime) or 3.4
	rt.prog = {
		def = def,
		ops = def.ops,
		idx = 1,
		nextAt = now,
		startedAt = now,
		deadline = now + maxTime,
		mem = {},
		entry = entry,
		targetChar = target ~= nil and target.character or nil,
		token = state.gen,
		attempted = false,
	}
	return true
end

local stepProg: any

stepProg = function(now: any)
	local guard: any = 0
	while rt.prog ~= nil and guard < 8 do
		guard += 1
		local prog: any = rt.prog
		if prog.token ~= state.gen then
			finishProg(now)
			return
		end
		if now > prog.deadline then
			cancelProg(now, false)
			return
		end
		if prog.idx > #prog.ops then
			finishProg(now)
			return
		end
		if now < prog.nextAt then
			return
		end
		local op: any = prog.ops[prog.idx]
		local fn: any = OPS[op.op]
		if fn == nil then
			finishProg(now)
			return
		end
		local res: any = fn(op, prog, now)
		if res == "done" then
			prog.idx += 1
			table.clear(prog.mem)
			prog.nextAt = now
		elseif res == "abort" then
			finishProg(now)
			return
		elseif type(res) == "number" then
			if res ~= res then
				res = 0.01
			end
			prog.nextAt = now + math.max(0.001, res)
			return
		else
			return
		end
	end
end

local fsFunction: any

fsFunction = function(name: any)
	local ok, fn = pcall(function()
		local env: any = _G
		if type(env) == "table" then
			local f: any = env[name]
			if type(f) == "function" then
				return f
			end
		end
		local genv: any = getgenv
		if type(genv) == "function" then
			local g: any = genv()
			if type(g) == "table" then
				local f: any = g[name]
				if type(f) == "function" then
					return f
				end
			end
		end
		return nil
	end)
	if ok and type(fn) == "function" then
		return fn
	end
	return nil
end

local copyContexts: any

copyContexts = function(source: any): any
	local out: any = {}
	if type(source) ~= "table" then
		return out
	end
	for key, plans in pairs(source) do
		if type(key) == "string" and type(plans) == "table" then
			local planCopy: any = {}
			for planId, entry in pairs(plans) do
				if type(planId) == "string" and type(entry) == "table" then
					planCopy[planId] = { n = entry.n, mean = entry.mean }
				end
			end
			out[key] = planCopy
		end
	end
	return out
end

local buildPayload: any

buildPayload = function()
	return {
		version = 2,
		updatedAt = os.time(),
		contexts = copyContexts(learned.contexts),
		stats = {
			fights = stats.fights,
			wins = stats.wins,
			losses = stats.losses,
			kills = stats.kills,
			deaths = stats.deaths,
			damageDealt = stats.damageDealt,
			damageTaken = stats.damageTaken,
			totalReward = stats.totalReward,
			avgReward = stats.avgReward,
			rewardCount = stats.rewardCount,
			lastPlan = stats.lastPlan,
			lastReward = stats.lastReward,
			updatedAt = stats.updatedAt,
		},
	}
end

local cleanContexts: any

cleanContexts = function(rawContexts: any): (any, number)
	local newContexts: any = {}
	local contextCount: any = 0
	if type(rawContexts) ~= "table" then
		return newContexts, 0
	end
	for key, plans in pairs(rawContexts) do
		if contextCount >= MAX_CONTEXTS then
			break
		end
		if type(key) == "string" and #key > 0 and #key <= 24 and type(plans) == "table" then
			local clean: any = {}
			local any: any = false
			for planId, entry in pairs(plans) do
				if type(planId) == "string" and PLAN_BY_ID[planId] ~= nil and type(entry) == "table" then
					local n: any = tonumber(entry.n)
					local mean: any = tonumber(entry.mean)
					if n ~= nil and mean ~= nil and n == n and mean == mean and n > 0 then
						n = math.floor(n)
						if n > 100000000 then
							n = 100000000
						end
						if mean > 100000 then
							mean = 100000
						elseif mean < -100000 then
							mean = -100000
						end
						clean[planId] = { n = n, mean = mean }
						any = true
					end
				end
			end
			if any then
				newContexts[key] = clean
				contextCount += 1
			end
		end
	end
	return newContexts, contextCount
end

local applyLoaded: any

applyLoaded = function(decoded: any): boolean
	if type(decoded) ~= "table" then
		return false
	end
	local newContexts: any = cleanContexts(decoded.contexts)
	local newStats: any = defaultStats()
	local rawStats: any = decoded.stats
	if type(rawStats) == "table" then
		for _, field in ipairs(NUMERIC_STATS) do
			local v: any = tonumber(rawStats[field])
			if v ~= nil and v == v and v ~= math.huge and v ~= -math.huge then
				newStats[field] = v
			end
		end
		if type(rawStats.lastPlan) == "string" and #rawStats.lastPlan > 0 and #rawStats.lastPlan <= 64 then
			newStats.lastPlan = rawStats.lastPlan
		end
	end
	for _, field in ipairs({ "fights", "wins", "losses", "kills", "deaths", "rewardCount" }) do
		local v: any = newStats[field]
		if v < 0 then
			v = 0
		end
		newStats[field] = math.floor(v)
	end
	for _, field in ipairs({ "damageDealt", "damageTaken", "updatedAt" }) do
		if newStats[field] < 0 then
			newStats[field] = 0
		end
	end
	if newStats.rewardCount > 0 then
		newStats.avgReward = newStats.totalReward / newStats.rewardCount
	else
		newStats.rewardCount = 0
		newStats.avgReward = 0
		newStats.lastReward = 0
	end
	learned.contexts = newContexts
	stats = newStats
	return true
end

local readSave: any

readSave = function(path: any)
	local readFn: any = fsFunction("readfile")
	if readFn == nil then
		return nil
	end
	local isFn: any = fsFunction("isfile")
	if isFn ~= nil then
		local okExists, exists = pcall(isFn, path)
		if not okExists or exists ~= true then
			return nil
		end
	end
	local okRead, raw = pcall(readFn, path)
	if not okRead or type(raw) ~= "string" or #raw == 0 then
		return nil
	end
	local okDec, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not okDec then
		return nil
	end
	return decoded
end
local PLAN_DEFS: { any } = {
	{
		id = "strafe_guard",
		name = "Strafe Guard",
		role = "spacing",
		minRange = 4.5,
		maxRange = 9.5,
		maxTime = 0.9,
		ops = { { op = "guard", mode = "orbit", min = 0.22, max = 0.36 } },
	},
	{
		id = "retreat_guard",
		name = "Retreat Reset",
		role = "retreat",
		maxRange = 11.5,
		maxTime = 0.9,
		ops = { { op = "guard", mode = "retreat", min = 0.26, max = 0.44 } },
	},
	{
		id = "bait_guard",
		name = "Wait / Bait",
		role = "bait",
		minRange = 5.0,
		maxRange = 16,
		maxTime = 1.1,
		ops = { { op = "guard", mode = "bait", min = 0.34, max = 0.58 } },
	},
	{
		id = "forward_dash",
		name = "Forward Dash",
		role = "dash",
		minRange = FWD_DASH_MIN,
		maxRange = 999,
		maxTime = 2.2,
		dashSlots = { "Forward" },
		ops = { { op = "forward_dash" } },
	},
	{
		id = "side_catch",
		name = "Side Dash Catch",
		role = "dash",
		minRange = 4.0,
		maxRange = SIDE_CATCH_RANGE,
		maxTime = 1.7,
		dashSlots = { "Side" },
		ops = {
			{ op = "side_to", stopDist = 4.6, timeout = 0.26 },
			{ op = "after_dash" },
		},
	},
	{
		id = "side_evade",
		name = "Side Dash Evade",
		role = "evade",
		maxRange = 10.5,
		maxTime = 0.8,
		dashSlots = { "Side" },
		ops = { { op = "side_evade" } },
	},
	{
		id = "hook_dash",
		name = "Hook Dash",
		role = "dash",
		minRange = 5.0,
		maxRange = HOOK_RANGE,
		maxTime = 2.7,
		tech = true,
		dashSlots = { "Side" },
		ops = { { op = "hook", range = STRIKE_RANGE + 0.6 } },
	},
	{
		id = "m1_chain_3",
		name = "M1 x3",
		role = "m1",
		maxRange = 5.6,
		maxTime = 1.9,
		ops = {
			{ op = "m1", range = STRIKE_RANGE },
			{ op = "m1", range = STRIKE_RANGE },
			{ op = "m1", range = STRIKE_RANGE },
		},
	},
	{
		id = "m1_3_normal",
		name = "3M1 > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 2.5,
		skills = { "NormalPunch" },
		ops = {
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "skill", name = "NormalPunch", range = STRIKE_RANGE + 0.65, preMin = 0.006, preMax = 0.012, afterMin = 0.04, afterMax = 0.08 },
		},
	},
	{
		id = "m1_2_cp_m1_np",
		name = "2M1 > CP > M1 > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.6,
		skills = { "ConsecutivePunches", "NormalPunch" },
		ops = {
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "skill", name = "ConsecutivePunches", range = STRIKE_RANGE + 0.55 },
			{ op = "wait", learned = "cpToM1", lmin = 0.25, lmax = 1.5, min = 0.56, max = 0.70 },
			{ op = "m1", range = STRIKE_RANGE + 0.55, retries = 1 },
			{ op = "skill", name = "NormalPunch", range = STRIKE_RANGE + 0.65, afterMin = 0.04, afterMax = 0.08 },
		},
	},
	{
		id = "cp_uppercut_normal",
		name = "CP > Uppercut > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 4.0,
		skills = { "ConsecutivePunches", "Uppercut", "NormalPunch" },
		ops = {
			{ op = "skill", name = "ConsecutivePunches", range = STRIKE_RANGE + 0.55 },
			{ op = "wait", learned = "cpToUpper", lmin = 0.25, lmax = 1.5, min = 0.56, max = 0.70 },
			{ op = "skill", name = "Uppercut", range = STRIKE_RANGE + 0.6 },
			{ op = "wait", learned = "upperNormal", lmin = 0.06, lmax = 0.32, min = 0.075, max = 0.13 },
			{ op = "skill", name = "NormalPunch", range = STRIKE_RANGE + 0.7, afterMin = 0.04, afterMax = 0.08 },
		},
	},
	{
		id = "uppercut_normal",
		name = "Uppercut > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.1,
		skills = { "Uppercut", "NormalPunch" },
		ops = {
			{ op = "skill", name = "Uppercut", range = STRIKE_RANGE + 0.6 },
			{ op = "wait", learned = "upperNormal", lmin = 0.06, lmax = 0.32, min = 0.075, max = 0.13 },
			{ op = "skill", name = "NormalPunch", range = STRIKE_RANGE + 0.7, afterMin = 0.04, afterMax = 0.08 },
		},
	},
	{
		id = "m1_3_shove",
		name = "3M1 > Shove > M1",
		role = "combo",
		maxRange = 5.6,
		maxTime = 2.7,
		skills = { "Shove" },
		ops = {
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "skill", name = "Shove", range = STRIKE_RANGE + 0.55, afterMin = 0.025, afterMax = 0.045 },
			{ op = "wait", learned = "shoveToM1", lmin = 0.06, lmax = 0.4, min = 0.09, max = 0.15 },
			{ op = "m1", range = STRIKE_RANGE + 0.55, retries = 1 },
		},
	},
	{
		id = "m1_3_cp",
		name = "3M1 > Consecutive Punches",
		role = "combo",
		maxRange = 5.6,
		maxTime = 2.9,
		skills = { "ConsecutivePunches" },
		ops = {
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE, noSettle = true },
			{ op = "skill", name = "ConsecutivePunches", range = STRIKE_RANGE + 0.55 },
			{ op = "wait", min = 0.34, max = 0.46 },
		},
	},
	{
		id = "downslam_cp",
		name = "3M1 > Downslam > CP",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.9,
		tech = true,
		skills = { "ConsecutivePunches" },
		ops = {
			{ op = "downslam" },
			{ op = "wait", learned = "downslamCp", lmin = 0.04, lmax = 0.24, min = 0.06, max = 0.10 },
			{ op = "skill", name = "ConsecutivePunches", range = STRIKE_RANGE + 0.7, timeout = 0.38 },
		},
	},
	{
		id = "uppercut_catch_shove",
		name = "Uppercut > Side Catch > Shove",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.8,
		skills = { "Uppercut", "Shove" },
		dashSlots = { "Side" },
		ops = {
			{ op = "skill", name = "Uppercut", range = STRIKE_RANGE + 0.6 },
			{ op = "wait", learned = "upperCatch", lmin = 0.06, lmax = 0.4, min = 0.13, max = 0.20 },
			{ op = "side_to", stopDist = 4.6, timeout = 0.26 },
			{ op = "skill", name = "Shove", range = STRIKE_RANGE + 0.65, afterMin = 0.03, afterMax = 0.05 },
		},
	},
	{
		id = "shove_first",
		name = "Shove > M1 > M1 > Skill",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.0,
		skills = { "Shove" },
		ops = {
			{ op = "skill", name = "Shove", range = STRIKE_RANGE + 0.55, afterMin = 0.03, afterMax = 0.05 },
			{ op = "wait", learned = "shoveToM1", lmin = 0.06, lmax = 0.4, min = 0.09, max = 0.15 },
			{ op = "m1", range = STRIKE_RANGE + 0.55, retries = 1, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE + 0.55, retries = 1, noSettle = true },
			{ op = "skill_any", names = { "ConsecutivePunches", "NormalPunch" }, range = STRIKE_RANGE + 0.65, afterMin = 0.03, afterMax = 0.05 },
		},
	},
	{
		id = "punish_chain",
		name = "Punish Chain",
		role = "punish",
		maxRange = 5.6,
		maxTime = 3.4,
		skills = {},
		ops = {
			{ op = "m1", range = STRIKE_RANGE + 0.3, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE + 0.3, noSettle = true },
			{ op = "m1", range = STRIKE_RANGE + 0.3, noSettle = true },
			{ op = "skill_any", names = { "NormalPunch", "ConsecutivePunches", "Shove" }, range = STRIKE_RANGE + 0.65 },
		},
	},
	{
		id = "wake_punish",
		name = "Wake Punish",
		role = "punish",
		maxRange = 999,
		maxTime = 3.4,
		ops = {
			{ op = "chase", stopDist = STRIKE_RANGE - 0.3, timeout = 0.9 },
			{ op = "m1", range = STRIKE_RANGE + 0.3 },
			{ op = "m1", range = STRIKE_RANGE + 0.3 },
			{ op = "m1", range = STRIKE_RANGE + 0.3 },
		},
	},
	{
		id = "shove_poke",
		name = "Shove > M1",
		role = "skill",
		maxRange = 5.6,
		maxTime = 1.7,
		skills = { "Shove" },
		ops = {
			{ op = "skill", name = "Shove", range = STRIKE_RANGE + 0.55, afterMin = 0.03, afterMax = 0.05 },
			{ op = "wait", learned = "shoveToM1", lmin = 0.06, lmax = 0.4, min = 0.09, max = 0.15 },
			{ op = "m1", range = STRIKE_RANGE + 0.55, retries = 1 },
		},
	},
	{
		id = "normal_punch_poke",
		name = "Normal Punch",
		role = "skill",
		maxRange = 6.2,
		maxTime = 1.6,
		skills = { "NormalPunch" },
		ops = {
			{ op = "skill", name = "NormalPunch", range = STRIKE_RANGE + 0.7, afterMin = 0.05, afterMax = 0.09 },
		},
	},
	{
		id = "consecutive_punches",
		name = "Consecutive Punches",
		role = "skill",
		maxRange = 5.8,
		maxTime = 2.1,
		skills = { "ConsecutivePunches" },
		ops = {
			{ op = "skill", name = "ConsecutivePunches", range = STRIKE_RANGE + 0.55 },
			{ op = "wait", min = 0.34, max = 0.46 },
		},
	},
}

PLANS = PLAN_DEFS

for _, plan in ipairs(PLANS) do
	plan.skills = plan.skills or {}
	plan.dashSlots = plan.dashSlots or {}
	plan.minRange = plan.minRange or 0
	plan.maxRange = plan.maxRange or 8
	plan.maxTime = plan.maxTime or 3.4
	plan.needsSkills = #plan.skills > 0
	plan.needsCombos = plan.role == "combo"
	local defaultCost: any = 1 + #plan.skills + #plan.dashSlots
	plan.cost = math.clamp(tonumber(plan.cost) or defaultCost, 1, 5)
	PLAN_BY_ID[plan.id] = plan
end

local planEligible: any

planEligible = function(plan: any, ctx: any, now: any, skipRange: any): boolean
	local f: any = CONFIG.Fights
	if f == nil or f.Enabled ~= true then
		return false
	end
	if ctx.selfStunned then
		return false
	end
	if plan.heroOnly and currentMoveset() ~= "StrongestHero" then
		return false
	end
	if rt.ult ~= nil and rt.ult.active == true and (plan.skills ~= nil and #plan.skills > 0 or plan.needsCombos == true or plan.tech == true) and rt.ult.counterUsed ~= true then
		return false
	end
	if plan.tech and f.UseTechs == false then
		return false
	end
	if plan.needsSkills and f.UseSkills == false then
		return false
	end
	if plan.needsCombos and f.UseCombos == false then
		return false
	end
	if plan.skills ~= nil then
		for _, name in ipairs(plan.skills) do
			if not slotReady(name) then
				return false
			end
		end
	end
	if plan.dashSlots ~= nil then
		for _, slot in ipairs(plan.dashSlots) do
			if not dashReady(slot) then
				return false
			end
		end
	end
	if plan.requirePressure and not ctx.pressure then
		return false
	end
	if skipRange ~= true and (ctx.distance < plan.minRange or ctx.distance > plan.maxRange) then
		return false
	end
	return true
end

local targetMode: any

targetMode = function(): string
	if CONFIG.Fights ~= nil and CONFIG.Fights.TargetMode == "Target" then
		return "Target"
	end
	return "Auto"
end

local targetKey: any

targetKey = function(): string
	if CONFIG.Fights ~= nil then
		return tostring(CONFIG.Fights.TargetKey or "")
	end
	return ""
end

local resolveTarget: any

resolveTarget = function(): any
	local mode: any = targetMode()
	local key: any = mode == "Target" and targetKey() or ""
	if mode == "Target" and key == "" then
		return nil
	end
	local ok, target = pcall(World.resolveTarget, mode, key, rt.stickyCharacter, true)
	if ok and type(target) == "table" then
		return target
	end
	return nil
end

local blockPressed: any

blockPressed = function(): boolean
	local ab: any = SSF.AutoBlock
	if type(ab) ~= "table" then
		return false
	end
	local block: any = ab.block
	if type(block) ~= "table" or type(block.isPressed) ~= "function" then
		return false
	end
	local ok, res = pcall(block.isPressed)
	return ok and res == true
end

local threatAtMe: any

threatAtMe = function(en: any, now: any): boolean
	if en == nil or en.character == nil then
		return false
	end
	local d: any = tonumber(en.flatDist) or 999
	if d > 11 then
		return false
	end
	local me: any = meView()
	if me == nil then
		return false
	end
	local toMe: any = flat(me.position - en.position)
	if toMe.Magnitude < 0.05 then
		return d <= 5.2
	end
	toMe = toMe.Unit
	local vel: any = en.velocity or Vector3.zero
	local ab: any = SSF.AutoBlock
	if type(ab) == "table" then
		local dashAt: any = type(ab.dashAt) == "table" and ab.dashAt[en.character] or nil
		if type(dashAt) == "number" and now - dashAt <= 0.28 then
			if vel:Dot(toMe) >= 6 or (en.look ~= nil and en.look:Dot(toMe) >= 0.35) then
				return true
			end
		end
		local decisions: any = type(ab.decisions) == "table" and ab.decisions[en.character] or nil
		if type(decisions) == "table" and decisions.inside == true then
			local t: any = tonumber(decisions.t) or -99
			if now - t <= 0.24 then
				return true
			end
		end
	end
	if en.dashing == true and (en.speed or 0) > 35 and vel:Dot(toMe) >= 12 then
		return true
	end
	return false
end

local buildDecisionCtx: any

buildDecisionCtx = function(me: any, en: any, now: any): any
	local closing: any = 0
	if en ~= nil and me ~= nil then
		local delta: any = flat(en.position - me.position)
		if delta.Magnitude > 0.05 then
			closing = -(en.velocity - me.velocity):Dot(delta.Unit)
		end
	end
	return {
		distance = en ~= nil and en.flatDist or 999,
		stunned = en ~= nil and en.stunned == true,
		blocking = en ~= nil and en.blocked == true,
		dashing = en ~= nil and en.dashing == true,
		closing = closing,
		pressure = en ~= nil and (enemyPressure(en, now, 8.5) or threatAtMe(en, now)),
		hpRatio = me ~= nil and me.hpRatio or 1,
		enemyHpRatio = en ~= nil and en.hpRatio or 1,
		selfStunned = me ~= nil and me.stunned == true,
	}
end

local pickWeighted: any

pickWeighted = function(cands: any): any
	local total: any = 0
	for i = 1, #cands do
		total += tonumber(cands[i].weight) or 0
	end
	if total <= 0 then
		return nil
	end
	local roll: any = hRng() * total
	local acc: any = 0
	for i = 1, #cands do
		acc += tonumber(cands[i].weight) or 0
		if roll <= acc then
			return cands[i].plan
		end
	end
	return cands[#cands].plan
end

local COMBO_ORDER: any = {
	"cp_uppercut_normal",
	"m1_2_cp_m1_np",
	"m1_3_normal",
	"m1_3_shove",
	"m1_3_cp",
	"downslam_cp",
	"uppercut_normal",
	"m1_chain_3",
}

local COMBO_WEIGHTS: any = {
	cp_uppercut_normal = 1.15,
	m1_2_cp_m1_np = 1.15,
	m1_3_normal = 1.0,
	m1_3_shove = 0.9,
	m1_3_cp = 1.0,
	downslam_cp = 0.85,
	uppercut_normal = 0.8,
	m1_chain_3 = 0.6,
}

local launchable: any

launchable = function(plan: any, ctx: any, now: any): boolean
	if plan == nil then
		return false
	end
	if not planEligible(plan, ctx, now) then
		return false
	end
	if trainingFocusActive() and not planFocusAllowed(plan.id) and UTILITY_PLANS[plan.id] ~= true then
		return false
	end
	return true
end

local tryLaunch: any

tryLaunch = function(id: any, ctx: any, now: any): boolean
	local plan: any = PLAN_BY_ID[id]
	if plan == nil then
		return false
	end
	if not launchable(plan, ctx, now) then
		return false
	end
	if rt.lockCharacter == nil then
		return false
	end
	return launchProg(plan, { character = rt.lockCharacter }, now)
end

local learnBonus: any

learnBonus = function(plan: any): number
	if CONFIG.Brain == nil then
		return 0
	end
	local learnOn: any = CONFIG.Brain.LearnFromMe == true or (CONFIG.Recorder ~= nil and CONFIG.Recorder.Enabled == true)
	if not learnOn then
		return 0
	end
	if Recorder == nil or type(Recorder.planBonus) ~= "function" then
		return 0
	end
	local ok, bonus = pcall(Recorder.planBonus, plan.id)
	if not ok or type(bonus) ~= "number" or bonus ~= bonus then
		return 0
	end
	local weight: any = math.clamp(tonumber(CONFIG.Brain.PatternWeight) or 0.45, 0, 2) * 1.5
	return weight * math.clamp(bonus, 0, 1)
end

local adaptBonus: any

adaptBonus = function(planId: any, ctx: any): number
	local bonus: any = extrasCall("adaptBias", planId, ctx)
	if type(bonus) ~= "number" or bonus ~= bonus then
		return 0
	end
	return math.clamp(bonus, -0.6, 0.6)
end

local pickUtility: any

pickUtility = function(ctx: any, now: any): any
	local best: any = nil
	local bestW: any = -math.huge
	local ids: any = { "strafe_guard", "retreat_guard", "bait_guard" }
	for i = 1, #ids do
		local plan: any = PLAN_BY_ID[ids[i]]
		if plan ~= nil and planEligible(plan, ctx, now, true) then
			local w: any = 0.8
			if ids[i] == "retreat_guard" and ctx.pressure then
				w = 1.2
			elseif ids[i] == "bait_guard" and ctx.blocking then
				w = 0.95
			end
			w += hRange(0, 0.2)
			w += adaptBonus(ids[i], ctx)
			if w > bestW then
				bestW = w
				best = plan
			end
		end
	end
	return best
end

local pickCombo: any

pickCombo = function(ctx: any, now: any, focusOn: any): any
	local cands: { any } = {}
	for i = 1, #COMBO_ORDER do
		local id: any = COMBO_ORDER[i]
		local plan: any = PLAN_BY_ID[id]
		if plan ~= nil and planEligible(plan, ctx, now) and (not focusOn or planFocusAllowed(id)) then
			local w: any = tonumber(COMBO_WEIGHTS[id]) or 0.5
			if state.training == true then
				local n, mean = planMean(id)
				if n >= 3 then
					w += math.clamp(mean / 40, -0.45, 0.45)
				end
			end
			w += learnBonus(plan) + adaptBonus(id, ctx)
			if w > 0.05 then
				cands[#cands + 1] = { plan = plan, weight = w }
			end
		end
	end
	if #cands == 0 then
		return nil
	end
	return pickWeighted(cands)
end

local neutralMove: any

neutralMove = function(me: any, enemy: any, now: any)
	if me == nil or enemy == nil then
		return
	end
	if now >= rt.orbitFlipAt then
		rt.orbitDir = hChance(0.5) and 1 or -1
		rt.orbitFlipAt = now + hRange(0.28, 0.75)
	end
	local dist: any = enemy.flatDist
	local tangent: any = Vector3.new(-enemy.dir.Z, 0, enemy.dir.X) * rt.orbitDir
	local moveDir
	if dist > ORBIT_RADIUS + 1.2 then
		moveDir = enemy.dir * 0.8 + tangent * 0.55
	elseif dist < ORBIT_RADIUS - 1.5 then
		moveDir = -enemy.dir * 0.8 + tangent * 0.55
	else
		moveDir = tangent * 0.9 + enemy.dir * ((ORBIT_RADIUS - dist) * 0.15)
	end
	if moveDir.Magnitude > 0.05 then
		setWorldDir(moveDir.Unit)
	else
		stopMove()
	end
end

local tryTrackDash: any

tryTrackDash = function(ctx: any, now: any, attemptFn: any): boolean
	local attempt: any = attemptFn or tryLaunch
	if attempt("hook_dash", ctx, now) then
		return true
	end
	if attempt("side_catch", ctx, now) then
		return true
	end
	if attempt("forward_dash", ctx, now) then
		return true
	end
	return false
end
-- ---------------------------------------------------------------------------
-- Awakening controller: lean state machine, no coroutines
-- ---------------------------------------------------------------------------
local ultConfigParts: any

ultConfigParts = function()
	local f: any = CONFIG.Fights
	if f == nil then
		return false, "Auto", 0.4, 15
	end
	local mode: any = f.UltimateMode
	if mode ~= "Recover" and mode ~= "Counter" then
		mode = "Auto"
	end
	local threshold: any = math.clamp(tonumber(f.UltimateHealth) or 0.4, 0.1, 0.85)
	local farMin: any = math.clamp(tonumber(f.UltimateFarMin) or 15, 6, 30)
	return f.UseUltimate == true, mode, threshold, farMin
end

local ultScan: any

ultScan = function()
	local strong: any = {}
	local count: any = 0
	local attr: any = false
	local add: any = function(raw: any)
		if type(raw) ~= "string" then
			return
		end
		for i = 1, #ULT_KEYS do
			local name: any = ULT_KEYS[i]
			if strong[name] ~= true and string.find(raw, name, 1, true) then
				strong[name] = true
				count += 1
				return
			end
		end
	end
	pcall(function()
		local sources: any = { LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }
		for s = 1, 2 do
			local src: any = sources[s]
			if src ~= nil then
				local kids: any = src:GetChildren()
				for i = 1, math.min(#kids, 64) do
					local kid: any = kids[i]
					if kid:IsA("Tool") then
						add(kid.Name)
					end
				end
			end
		end
		local targets: any = { LocalPlayer, LocalPlayer.Character }
		for s = 1, 2 do
			local obj: any = targets[s]
			if obj ~= nil then
				local attrs: any = obj:GetAttributes()
				local seen: any = 0
				for key, val in pairs(attrs) do
					seen += 1
					if seen > 80 then
						break
					end
					if val == true then
						local low: any = string.lower(tostring(key))
						if string.find(low, "awaken", 1, true) or string.find(low, "seriousmode", 1, true) then
							attr = true
						end
					end
				end
			end
		end
	end)
	return { strong = strong, count = count, attr = attr }
end

local ultUpdateState: any

ultUpdateState = function(now: any)
	local u: any = rt.ult
	if u == nil then
		return false
	end
	if now - (tonumber(u.scanAt) or 0) < 0.035 then
		return u.active == true
	end
	u.scanAt = now
	local scan: any = ultScan()
	local active: any = scan.count > 0 or scan.attr == true
	u.strong = scan.strong
	u.strongCount = scan.count
	u.attr = scan.attr
	if active and not u.active then
		u.active = true
		u.engaged = false
		u.mode = ""
		u.phase = "idle"
		u.lockAim = false
		u.buildBias = false
		u.gPending = false
		u.planDone = false
		u.castCount = 0
		u.castSkill = ""
		u.castAt = -99
		u.targetChar = nil
		u.cinematicAt = -99
		u.victimChar = nil
		u.victimWasTarget = nil
		u.spareAttempts = 0
		u.spareAt = -99
		u.spareWorked = false
		u.finishCounted = false
		u.counterUsed = false
		u.counterUntil = -99
		u.counterPending = false
		u.counterAt = -99
		u.counterTarget = nil
		u.recoverStart = 0
		u.recoverUntil = 0
		u.startPos = nil
		u.recastAt = -99
		u.rideUntil = -99
		u.doneAt = -99
		u.aimPoint = nil
		u.aimChoice = nil
		u.aimSkill = nil
		u.aimKey = nil
		u.aimUntil = -99
	elseif u.active and not active then
		u.active = false
		u.planDone = false
		u.lockAim = false
		u.buildBias = false
		u.counterPending = false
		u.counterUsed = false
		u.counterUntil = -99
		u.counterAt = -99
		u.counterTarget = nil
		u.aimPoint = nil
		u.aimChoice = nil
		u.aimSkill = nil
		u.aimKey = nil
	end
	return active
end

local ultUnit: any

ultUnit = function(ch: any)
	if ch == nil or ch.Parent == nil then
		return nil
	end
	local hum: any = findHumanoid(ch)
	local root: any = findRoot(ch)
	if hum == nil or root == nil or (tonumber(hum.Health) or 0) <= 0 then
		return nil
	end
	return { character = ch, humanoid = hum, root = root, position = root.Position }
end

local ultLiveMe: any

ultLiveMe = function()
	local ch: any = LocalPlayer.Character
	local unit: any = ultUnit(ch)
	if unit == nil then
		return nil
	end
	local hum: any = unit.humanoid
	local root: any = unit.root
	local health: any = tonumber(hum.Health) or 0
	local maxHealth: any = tonumber(hum.MaxHealth) or 100
	return {
		character = ch,
		root = root,
		humanoid = hum,
		position = root.Position,
		velocity = flat(root.AssemblyLinearVelocity or Vector3.zero),
		hpRatio = maxHealth > 0 and health / maxHealth or 0,
		anchored = root.Anchored == true,
		walkSpeed = tonumber(hum.WalkSpeed) or 16,
	}
end

local ultEnemyList: any

ultEnemyList = function(me: any)
	local list: any = {}
	if me == nil or type(rt.enemies) ~= "table" then
		return list
	end
	for i = 1, math.min(#rt.enemies, 48) do
		local e: any = rt.enemies[i]
		local unit: any = e ~= nil and e.alive ~= false and ultUnit(e.character) or nil
		if unit ~= nil then
			local pos: any = unit.position
			list[#list + 1] = {
				character = unit.character,
				humanoid = unit.humanoid,
				root = unit.root,
				position = pos,
				flatDistance = flat(pos - me.position).Magnitude,
				key = tostring(e.key or ""),
			}
		end
	end
	return list
end

local ultPick: any

ultPick = function(list: any, far: any)
	local best: any = nil
	for i = 1, #list do
		local e: any = list[i]
		if best == nil or (far and e.flatDistance > best.flatDistance) or (not far and e.flatDistance < best.flatDistance) then
			best = e
		end
	end
	return best
end

local ultSnapAim: any

ultSnapAim = function(point: any)
	if point == nil then
		return
	end
	local ch: any = LocalPlayer.Character
	if ch ~= nil then
		pcall(World.rotateRootToward, ch, point, nil)
	end
	local camera: any = Workspace.CurrentCamera
	if camera ~= nil then
		local root: any = ch ~= nil and findRoot(ch) or nil
		pcall(World.rotateCameraToward, camera, point, nil, root ~= nil and root.Position or nil)
	end
end

local ultHasSkill: any

ultHasSkill = function(name: any)
	local u: any = rt.ult
	return u.strong[name] == true or ((tonumber(u.strongCount) or 0) == 0 and u.attr == true)
end

local ultSetPhase: any

ultSetPhase = function(phase: any)
	rt.ult.phase = phase
end

-- Recover path: retreat to farMin, aim, cast Serious Punch or Table Flip, ride it out.
local ultRecoverStep: any

ultRecoverStep = function(now: any)
	local u: any = rt.ult
	u.lockAim = true
	u.buildBias = false
	local phase: any = tostring(u.phase or "idle")
	if phase == "engage" then
		stopMove()
		u.recoverStart = now
		u.recoverUntil = now + 1.85
		u.recastAt = -99
		u.rideUntil = -99
		u.aimPoint = nil
		u.aimChoice = nil
		u.aimSkill = nil
		u.aimKey = nil
		u.aimUntil = -99
		u.planDone = false
		ultSetPhase("retreat")
		return
	end
	if phase == "retreat" then
		local me: any = ultLiveMe()
		local list: any = me ~= nil and ultEnemyList(me) or {}
		if not u.active or me == nil then
			stopMove()
			ultSetPhase("done")
			return
		end
		if #list == 0 then
			stopMove()
			ultSetPhase("wait_enemy")
			return
		end
		local _, _, _, farMin = ultConfigParts()
		local near: any = ultPick(list, false)
		if near == nil or near.flatDistance >= farMin + 1 or now >= (tonumber(u.recoverUntil) or 0) then
			stopMove()
			ultSetPhase("aim")
			return
		end
		local dir: any = flat(me.position - near.position)
		if dir.Magnitude > 0.05 then
			setWorldDir(dir.Unit)
		else
			setWorldDir(Vector3.new(1, 0, 0))
		end
		return
	end
	if phase == "aim" then
		local me: any = ultLiveMe()
		if not u.active or me == nil then
			stopMove()
			ultSetPhase("done")
			return
		end
		local list: any = ultEnemyList(me)
		if #list == 0 then
			stopMove()
			ultSetPhase("wait_enemy")
			return
		end
		if u.aimChoice == nil then
			local _, _, _, farMin = ultConfigParts()
			local far: any = ultPick(list, true)
			local punch: any = ultHasSkill("Serious Punch")
			local choice: any = nil
			local aim: any = nil
			if punch and far ~= nil and far.flatDistance >= farMin - 0.25 then
				choice = "punch"
				aim = far
			elseif ultHasSkill("Table Flip") then
				choice = "flip"
				aim = ultPick(list, false)
			elseif punch then
				choice = "punch"
				aim = far
			end
			if choice == nil or aim == nil then
				u.aimChoice = "none"
				stopMove()
				ultSetPhase("no_skill")
				return
			end
			local lead: any = aim.root.AssemblyLinearVelocity or Vector3.zero
			local point: any = aim.position + flat(lead) * (choice == "punch" and 0.16 or 0.05)
			u.aimChoice = choice
			u.aimPoint = point
			u.aimSkill = choice == "punch" and "Serious Punch" or "Table Flip"
			u.aimKey = choice == "punch" and ULT_THREE or ULT_TWO
			u.aimUntil = now + hRange(0.015, 0.03)
			ultSnapAim(point)
			stopMove()
			return
		end
		if u.aimChoice == "none" then
			stopMove()
			ultSetPhase("no_skill")
			return
		end
		ultSnapAim(u.aimPoint)
		stopMove()
		if now < (tonumber(u.aimUntil) or 0) then
			return
		end
		u.castCount = 1
		u.castSkill = tostring(u.aimSkill or "Serious Punch")
		u.castAt = now
		u.recastAt = now + 0.38
		u.rideUntil = now + 10.6
		ultSetPhase("cast")
		if rt.activeEntry ~= nil then
			rt.activeEntry.attempted = true
		end
		Input.tapKey(u.aimKey or ULT_THREE, hHold(0.05, 0.085))
		if u.aimChoice == "punch" then
			ultStats.punches += 1
			ultStats.outcome = "serious-punch"
		else
			ultStats.flips += 1
			ultStats.outcome = "table-flip"
		end
		return
	end
	if phase == "no_skill" then
		stopMove()
		if not u.active then
			ultSetPhase("done")
			return
		end
		local me: any = ultLiveMe()
		local list: any = me ~= nil and ultEnemyList(me) or {}
		if me == nil then
			ultSetPhase("done")
			return
		end
		if #list == 0 then
			ultSetPhase("wait_enemy")
			return
		end
		if ultHasSkill("Serious Punch") or ultHasSkill("Table Flip") then
			u.aimChoice = nil
			u.aimPoint = nil
			u.aimSkill = nil
			u.aimKey = nil
			u.aimUntil = -99
			u.recoverUntil = now + 1.85
			ultSetPhase("retreat")
		end
		return
	end
	if phase == "wait_enemy" then
		stopMove()
		if not u.active then
			ultSetPhase("done")
			return
		end
		local me: any = ultLiveMe()
		local list: any = me ~= nil and ultEnemyList(me) or {}
		if me ~= nil and #list > 0 then
			u.recoverUntil = now + 1.85
			ultSetPhase("retreat")
		end
		return
	end
	if phase == "cast" then
		stopMove()
		if not u.active then
			ultSetPhase("done")
			return
		end
		if (tonumber(u.castCount) or 0) == 1 and now >= (tonumber(u.recastAt) or 0) then
			u.castCount = 2
			if ultHasSkill(tostring(u.castSkill or "")) then
				Input.tapKey(u.aimKey or ULT_THREE, hHold(0.05, 0.085))
			end
		end
		if now >= (tonumber(u.rideUntil) or now) then
			ultSetPhase("done")
		end
		return
	end
	stopMove()
	ultSetPhase("done")
end

-- Counter path: Death Counter stance, detect the cinematic, finish or spare.
local ultCounterFinish: any

ultCounterFinish = function(now: any)
	local u: any = rt.ult
	stopMove()
	local v: any = u.victimChar
	local cinematicAt: any = tonumber(u.cinematicAt) or -99
	if cinematicAt >= 0 and v ~= nil then
		local vh: any = v.Parent ~= nil and findHumanoid(v) or nil
		local dead: any = v.Parent == nil or (vh ~= nil and (tonumber(vh.Health) or 1) <= 0)
		if u.victimWasTarget == true then
			if dead and not u.finishCounted then
				u.finishCounted = true
				ultStats.finishes += 1
				ultStats.outcome = "target-down"
			end
		elseif dead then
			u.phase = "finish"
			ultStats.outcome = "counter-kill"
		elseif u.spareWorked or ((tonumber(u.spareAttempts) or 0) > 0 and (u.phase == "spared" or not u.active)) then
			u.spareWorked = true
			ultStats.spares += 1
			ultStats.outcome = "spared"
		end
	end
	u.counterUntil = -99
	u.cinematicAt = -99
	ultSetPhase("done")
end

local ultCounterStep: any

ultCounterStep = function(now: any)
	local u: any = rt.ult
	u.lockAim = true
	u.buildBias = false
	local phase: any = tostring(u.phase or "idle")
	if phase == "engage" then
		stopMove()
		local me: any = ultLiveMe()
		u.startPos = me ~= nil and me.position or nil
		u.castAt = now
		u.cinematicAt = -99
		u.doneAt = -99
		u.victimChar = nil
		u.victimWasTarget = nil
		u.spareAttempts = 0
		u.spareAt = -99
		u.spareWorked = false
		u.finishCounted = false
		ultSetPhase("cast")
		return
	end
	if phase == "done" then
		return
	end
	local castAt: any = tonumber(u.castAt) or now
	local stanceEnd: any = tonumber(u.counterUntil) or -99
	if stanceEnd < 0 then
		stanceEnd = castAt + 10.75
	end
	local hardEnd: any = castAt + 24.0
	if now >= hardEnd or not u.active then
		ultCounterFinish(now)
		return
	end
	local me: any = ultLiveMe()
	if me == nil then
		ultCounterFinish(now)
		return
	end
	local list: any = ultEnemyList(me)
	local v: any = u.victimChar
	if (tonumber(u.cinematicAt) or -99) < 0 then
		if now >= stanceEnd then
			ultCounterFinish(now)
			return
		end
		local near: any = now - castAt >= 0.10 and ultPick(list, false) or nil
		local moved: any = u.startPos ~= nil and flat(me.position - u.startPos).Magnitude or 0
		local nearSlow: any = near ~= nil and (near.root.Anchored == true or (tonumber(near.humanoid.WalkSpeed) or 16) <= 1)
		if near ~= nil and ((moved >= 2.2 and near.flatDistance <= 14) or (near.flatDistance <= 9 and ((me.anchored or me.walkSpeed <= 1) or nearSlow))) then
			u.cinematicAt = now
			u.victimChar = near.character
			u.victimWasTarget = near.character == u.targetChar
			v = near.character
		end
	end
	local cinematicAt: any = tonumber(u.cinematicAt) or -99
	if cinematicAt >= 0 then
		stopMove()
		local vh: any = v ~= nil and v.Parent ~= nil and findHumanoid(v) or nil
		local alive: any = vh ~= nil and (tonumber(vh.Health) or 0) > 0
		if u.victimWasTarget == true then
			u.phase = "finish"
			if not alive or now - cinematicAt > 14.0 then
				ultCounterFinish(now)
			end
			return
		end
		u.phase = "spare"
		local attempts: any = tonumber(u.spareAttempts) or 0
		local since: any = now - cinematicAt
		if not alive or since > 15.0 or (attempts >= 6 and since > 2.6) then
			ultCounterFinish(now)
			return
		end
		if attempts > 0 and since >= 0.55 and not me.anchored and me.walkSpeed > 1 then
			u.spareWorked = true
			u.phase = "spared"
			ultCounterFinish(now)
			return
		end
		if attempts < 6 and since <= 1.9 and now - (tonumber(u.spareAt) or -99) >= 0.18 then
			u.spareAttempts = attempts + 1
			u.spareAt = now
			Input.tapKey(ULT_R, hHold(0.05, 0.085))
		end
		return
	end
	u.phase = "stance"
	local tgt: any = ultUnit(rt.lockCharacter)
	local near: any = ultPick(list, false)
	ultSnapAim(tgt ~= nil and tgt.position or (near ~= nil and near.position or nil))
	stopMove()
end

local ultTick: any

ultTick = function(now: any)
	local u: any = rt.ult
	if u == nil then
		return
	end
	local active: any = ultUpdateState(now)
	local enabled, cfgMode, threshold = ultConfigParts()
	if not enabled then
		if u.gPending or u.engaged or u.lockAim or u.buildBias or u.counterPending or u.counterUsed then
			u.gPending = false
			u.engaged = false
			u.mode = ""
			u.lockAim = false
			u.buildBias = false
			u.phase = "idle"
			u.counterPending = false
			u.counterUsed = false
			u.counterUntil = -99
			u.counterAt = -99
			u.counterTarget = nil
			u.planDone = false
			if rt.prog ~= nil and rt.active ~= nil and rt.active.ultimate == true then
				cancelProg(now, true)
			end
		end
		return
	end
	local me: any = ultLiveMe()
	if me == nil then
		u.gPending = false
		return
	end
	local mode: any = cfgMode
	if cfgMode == "Auto" then
		mode = me.hpRatio <= threshold and "recover" or "counter"
	end
	if active then
		u.gPending = false
		if u.counterPending then
			local readyAt: any = tonumber(u.counterAt) or 0
			if now >= readyAt and u.counterUsed ~= true then
				local tgt: any = ultUnit(u.counterTarget) or ultUnit(rt.lockCharacter) or ultPick(ultEnemyList(me), false)
				u.counterPending = false
				if tgt ~= nil then
					u.counterUsed = true
					u.counterUntil = now + 10.75
					u.engaged = true
					u.mode = "counter"
					u.lockAim = true
					u.buildBias = false
					u.phase = "engage"
					u.castCount = 1
					u.castSkill = "Death Counter"
					u.castAt = now
					u.targetChar = tgt.character
					u.cinematicAt = -99
					u.victimChar = nil
					u.victimWasTarget = nil
					u.spareAttempts = 0
					u.spareAt = -99
					u.spareWorked = false
					u.finishCounted = false
					u.planDone = false
					u.startPos = me.position
					u.doneAt = -99
					ultSnapAim(tgt.position)
					if rt.prog ~= nil or rt.active ~= nil then
						cancelProg(now, true)
					else
						clearIntent(true)
					end
					Input.tapKey(ULT_ONE, hHold(0.05, 0.085))
					ultStats.counters += 1
					ultStats.casts += 1
					ultStats.outcome = "counter"
				end
			end
			return
		end
		if u.planDone then
			u.lockAim = false
		elseif u.engaged then
			local phase: any = tostring(u.phase or "idle")
			if phase == "done" then
				stopMove()
				u.planDone = true
				u.engaged = false
				u.lockAim = false
				u.buildBias = false
				u.mode = ""
				u.phase = "idle"
			elseif u.mode == "counter" then
				ultCounterStep(now)
			else
				ultRecoverStep(now)
			end
		elseif mode == "recover" then
			u.mode = "recover"
			u.engaged = true
			u.lockAim = true
			u.buildBias = false
			u.phase = "engage"
			u.castCount = 0
			u.castSkill = ""
			u.castAt = -99
			u.recoverStart = now
			u.recoverUntil = now + 1.85
			u.recastAt = -99
			u.rideUntil = -99
			u.planDone = false
			ultStats.casts += 1
			ultStats.outcome = "recovering"
			if rt.prog ~= nil or rt.active ~= nil then
				cancelProg(now, true)
			end
			ultRecoverStep(now)
		else
			u.mode = "counter"
			u.lockAim = false
			u.buildBias = true
			u.phase = "armed"
		end
		return
	end
	if u.engaged then
		u.engaged = false
		u.mode = ""
		u.phase = "idle"
		stopMove()
	end
	u.lockAim = false
	u.buildBias = mode == "counter"
	if u.gPending then
		if now - (tonumber(u.gAt) or -99) >= 0.30 then
			u.gPending = false
			u.nextGAt = now + 0.55
		end
		return
	end
	if mode == "recover" and me.hpRatio > threshold + 0.03 then
		u.nextGAt = math.max(tonumber(u.nextGAt) or 0, now + 0.25)
		return
	end
	if now >= (tonumber(u.nextGAt) or 0) then
		u.gAt = now
		u.gPending = true
		u.nextGAt = now + 0.42
		Input.tapKey(ULT_G, hHold(0.05, 0.085))
	end
end

local onIncoming: any

onIncoming = function(character: any, _move: any, _hitAt: any, _endsAt: any, _track: any, delay: any)
	local u: any = rt.ult
	if u == nil then
		return false
	end
	local f: any = CONFIG.Fights
	if f == nil or f.Enabled ~= true then
		return false
	end
	local now: any = nowFn()
	if u.active ~= true then
		u.counterPending = false
		return false
	end
	local phase: any = tostring(u.phase or "")
	local inStance: any = u.counterUsed == true and (now < (tonumber(u.counterUntil) or -99) or (tonumber(u.cinematicAt) or -99) >= 0)
	local inCast: any = phase == "cast" or phase == "stance" or phase == "finish" or phase == "spare" or phase == "spared" or phase == "stance_end"
	if inStance or inCast or u.counterPending == true then
		return true
	end
	if u.counterUsed == true then
		return false
	end
	if u.engaged == true and u.mode == "recover" then
		return false
	end
	local casting: any = (tonumber(u.castCount) or 0) > 0 and tostring(u.castSkill or "") ~= ""
	if casting then
		return false
	end
	local tgt: any = ultUnit(character) or ultUnit(rt.lockCharacter)
	if tgt == nil then
		return false
	end
	u.mode = "counter"
	u.buildBias = true
	u.counterPending = true
	u.counterTarget = character
	u.counterAt = now + math.clamp(tonumber(delay) or 0.04, 0.0, 0.25)
	return true
end

-- ---------------------------------------------------------------------------
-- Block feedback and ragdoll wake tracking
-- ---------------------------------------------------------------------------
local onBlocked: any

onBlocked = function(character: any, _move: any)
	if character == nil or state.started ~= true then
		return
	end
	local f: any = CONFIG.Fights
	if f == nil or f.Enabled ~= true then
		return
	end
	local now: any = nowFn()
	rt.critAt = now
	rt.critUntil = now + hRange(0.26, 0.35)
	rt.critChar = character
	rt.critSeen = false
end

local updateStunTracking: any

updateStunTracking = function(now: any)
	local me: any = meView()
	local myChar: any = me ~= nil and me.character or nil
	local list: any = rt.enemies
	local watched: any = {}
	local limit: any = math.min(#list, 48)
	for i = 1, limit do
		local e: any = list[i]
		local ch: any = e ~= nil and e.character or nil
		if ch ~= nil and ch ~= myChar and e.alive ~= false and (tonumber(e.health) or 0) > 0 then
			watched[ch] = true
			local stunned: any = e.stunned == true
			local rec: any = rt.stunTrack[ch]
			if rec == nil then
				rt.stunTrack[ch] = { wasStunned = stunned, wokeAt = -99 }
			else
				if rec.wasStunned and not stunned then
					rec.wokeAt = now
					rt.wakeChar = ch
					rt.wakeUntil = now + 0.55
				end
				rec.wasStunned = stunned
				local wokeAt: any = tonumber(rec.wokeAt) or -99
				if now >= wokeAt and now - wokeAt <= 0.6 then
					local dashAt: any = nil
					local ab: any = SSF.AutoBlock
					if type(ab) == "table" and type(ab.dashAt) == "table" then
						dashAt = ab.dashAt[ch]
					end
					if e.dashing == true or (type(dashAt) == "number" and now - dashAt <= 0.25) then
						rt.evasiveUntil = now + 0.32
						rt.evasiveChar = ch
					end
				end
			end
		end
	end
	local count: any = 0
	for ch in pairs(rt.stunTrack) do
		if watched[ch] then
			count += 1
		else
			rt.stunTrack[ch] = nil
		end
	end
	if count > 96 then
		local excess: any = count - 64
		for ch, rec in pairs(rt.stunTrack) do
			if excess <= 0 then
				break
			end
			if rec.wasStunned ~= true then
				rt.stunTrack[ch] = nil
				excess -= 1
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Perception and session bookkeeping
-- ---------------------------------------------------------------------------
local safeMe: any

safeMe = function()
	local ok, me = pcall(World.me)
	if ok and type(me) == "table" then
		return me
	end
	return nil
end

local safeEnemies: any

safeEnemies = function()
	local ok, list = pcall(World.enemies)
	if ok and type(list) == "table" then
		return list
	end
	return {}
end

local perception: any

perception = function(now: any)
	local me: any = safeMe()
	local enemies: any = safeEnemies()
	rt.enemies = enemies
	local myChar: any = nil
	local alive: any = false
	local hp: any = 0
	if me ~= nil then
		myChar = me.character
		hp = tonumber(me.health) or 0
		alive = me.alive == true and hp > 0
	end
	if alive then
		if rt.wasAlive and rt.lastSelfHealth ~= nil and hp < rt.lastSelfHealth - 0.001 then
			local dmg: any = rt.lastSelfHealth - hp
			stats.damageTaken += dmg
			creditTaken(dmg, now)
			rt.lastSelfDamageAt = now
			dirty = true
			noteCombat(now)
		end
		rt.lastSelfHealth = hp
		rt.wasAlive = true
	else
		if rt.wasAlive then
			stats.deaths += 1
			creditDeath(now)
			if rt.inFight then
				if not rt.lossRecorded then
					stats.losses += 1
					rt.lossRecorded = true
				end
				rt.inFight = false
			end
			dirty = true
			rt.wasAlive = false
			rt.lastSelfHealth = nil
			rt.lastTargetName = "none"
			cancelProg(now, true)
		end
	end
	local seen: any = {}
	for _, e in ipairs(enemies) do
		local ch: any = e.character
		if ch ~= nil and ch ~= myChar then
			local ehp: any = tonumber(e.health)
			if ehp ~= nil then
				seen[ch] = true
				local rec: any = rt.tracked[ch]
				if rec == nil then
					if ehp > 0 then
						rt.tracked[ch] = { health = ehp, humanoid = e.humanoid }
					end
				else
					if e.humanoid ~= nil then
						rec.humanoid = e.humanoid
					end
					if ehp <= 0 then
						if rec.health > 0 then
							stats.damageDealt += rec.health
							creditDealt(rec.health, now)
							registerKill(now)
						end
						rt.tracked[ch] = nil
					else
						if ehp < rec.health - 0.001 then
							local dmg: any = rec.health - ehp
							stats.damageDealt += dmg
							creditDealt(dmg, now)
							dirty = true
							noteCombat(now)
						end
						rec.health = ehp
					end
				end
			end
		end
	end
	for ch, rec in pairs(rt.tracked) do
		if not seen[ch] then
			local hum: any = rec.humanoid
			local dead: any = false
			if hum ~= nil then
				local ok, res = pcall(function()
					return hum.Parent ~= nil and (tonumber(hum.Health) or 1) <= 0
				end)
				dead = ok and res == true
			end
			if dead and rec.health > 0 then
				stats.damageDealt += rec.health
				creditDealt(rec.health, now)
				registerKill(now)
			end
			rt.tracked[ch] = nil
		end
	end
	if rt.inFight and now - rt.lastCombatAt > 5 then
		rt.inFight = false
	end
end

local ensureApm: any

ensureApm = function(limit: any)
	if apm ~= nil then
		return
	end
	if Humanizer == nil or Humanizer.apm == nil or type(Humanizer.apm.new) ~= "function" then
		return
	end
	local ok, gov = pcall(function()
		return Humanizer.apm:new(limit)
	end)
	if ok and type(gov) == "table" then
		apm = gov
		lastApmLimit = limit
	end
end

local syncConfig: any

syncConfig = function()
	local brainCfg: any = CONFIG.Brain
	if brainCfg == nil then
		return
	end
	if brainCfg.Training ~= nil then
		state.training = brainCfg.Training == true
	end
	local limit: any = tonumber(brainCfg.APMLimit) or 320
	if limit < 1 then
		limit = 1
	end
	if apm == nil then
		ensureApm(limit)
	end
	if apm ~= nil and lastApmLimit ~= limit then
		local ok: any = pcall(function()
			apm:setLimit(limit)
		end)
		if ok then
			lastApmLimit = limit
		end
	end
end

-- ---------------------------------------------------------------------------
-- Aim tick (RenderStepped): continuous tracking, faster while committing
-- ---------------------------------------------------------------------------
local aimTick: any

aimTick = function(dt: any)
	if not state.started then
		return
	end
	local fightCfg: any = CONFIG.Fights
	if fightCfg == nil or fightCfg.Enabled ~= true or fightCfg.AutoAim == false then
		return
	end
	local step: any = tonumber(dt) or 0.016
	if step < 0.004 then
		step = 0.004
	elseif step > 0.05 then
		step = 0.05
	end
	local u: any = rt.ult
	if u ~= nil and (u.lockAim == true or (u.active == true and u.engaged == true)) then
		return
	end
	local targetChar: any = rt.lockCharacter
	if targetChar == nil or targetChar.Parent == nil then
		return
	end
	local myChar: any = LocalPlayer.Character
	if myChar == nil or myChar.Parent == nil then
		return
	end
	if World.isStunned(myChar) then
		return
	end
	local myRoot: any = findRoot(myChar)
	local myHum: any = findHumanoid(myChar)
	if myRoot == nil or myHum == nil or (tonumber(myHum.Health) or 0) <= 0 then
		return
	end
	local en: any = enemyView(targetChar)
	if en == nil then
		return
	end
	local focused: any = nowFn() < rt.faceUntil
	local lead: any = focused and 0.05 or 0.04
	local aimPoint: any = en.position + en.velocity * lead
	local blockCfg: any = CONFIG.AutoBlock
	local blockRotating: any = blockCfg ~= nil and blockCfg.Enabled == true and blockCfg.rotate ~= false and World.isBlocking(myChar)
	if not blockRotating then
		pcall(World.rotateRootToward, myChar, aimPoint, (focused and 20 or 13) * step)
	end
	local camera: any = Workspace.CurrentCamera
	if camera ~= nil then
		pcall(World.rotateCameraToward, camera, aimPoint, (focused and 16 or 11) * step, myRoot.Position)
	end
end

-- ---------------------------------------------------------------------------
-- Neutral game: block-punish, threat gate, wake/evasive tracking, combo pick
-- ---------------------------------------------------------------------------
local attempt: any

attempt = function(id: any, ctx: any, now: any): boolean
	local plan: any = PLAN_BY_ID[id]
	if plan == nil then
		return false
	end
	if not launchable(plan, ctx, now) then
		return false
	end
	if not consume(1) then
		return false
	end
	if rt.lockCharacter == nil then
		return false
	end
	return launchProg(plan, { character = rt.lockCharacter }, now)
end

local neutral: any

neutral = function(now: any)
	if rt.prog ~= nil then
		return
	end
	local u: any = rt.ult
	if u ~= nil and u.active == true and u.engaged == true then
		return
	end
	local me: any = meView()
	if me == nil or me.stunned == true then
		if me == nil then
			stopMove()
		end
		return
	end
	local mode: any = targetMode()
	local key: any = mode == "Target" and targetKey() or ""
	local signature: any = mode .. "|" .. key
	if signature ~= rt.targetSignature then
		rt.targetSignature = signature
		rt.lockCharacter = nil
		if mode == "Auto" then
			rt.stickyCharacter = nil
		end
	end
	local target: any = resolveTarget()
	local character: any = target ~= nil and target.character or nil
	if character ~= rt.lockCharacter then
		rt.lockCharacter = character
		if mode == "Auto" then
			rt.stickyCharacter = character
		else
			rt.stickyCharacter = nil
		end
	end
	if target == nil or character == nil then
		rt.lastTargetName = "none"
		rt.lockCharacter = nil
		if mode == "Auto" then
			rt.stickyCharacter = nil
		end
		stopMove()
		return
	end
	rt.lastTargetName = tostring(target.label or target.name or "enemy")
	local en: any = enemyView(character)
	if en == nil then
		stopMove()
		return
	end
	local ctx: any = buildDecisionCtx(me, en, now)
	local critAt: any = tonumber(rt.critAt) or -99
	if rt.critChar == character and now <= critAt + 0.9 then
		if blockPressed() then
			rt.critSeen = true
			stopMove()
			return
		end
		if rt.critSeen == true then
			rt.critSeen = false
			rt.critUntil = now + hRange(0.10, 0.16)
		end
		if now <= (tonumber(rt.critUntil) or -99) then
			if en.flatDist <= STRIKE_RANGE then
				local hasSkill: any = slotReady("NormalPunch") or slotReady("ConsecutivePunches") or slotReady("Shove")
				if hasSkill and attempt("punish_chain", ctx, now) then
					return
				end
				if attempt("m1_chain_3", ctx, now) then
					return
				end
			elseif en.flatDist <= STRIKE_RANGE + 5 then
				if attempt("wake_punish", ctx, now) then
					return
				end
			end
		end
	end
	local ab: any = SSF.AutoBlock
	local dashAt: any = nil
	if type(ab) == "table" and type(ab.dashAt) == "table" then
		dashAt = ab.dashAt[character]
	end
	if threatAtMe(en, now) then
		local dashingNow: any = en.dashing == true or (type(dashAt) == "number" and now - dashAt <= 0.28)
		if dashingNow and not blockPressed() and dashReady("Side") then
			if attempt("side_evade", ctx, now) then
				return
			end
		end
		stopMove()
		return
	end
	if en.stunned == true then
		for i = 1, #COMBO_ORDER do
			if attempt(COMBO_ORDER[i], ctx, now) then
				return
			end
		end
	end
	if rt.wakeChar == character and now <= (tonumber(rt.wakeUntil) or -99) and en.blocked ~= true and en.flatDist <= 14 then
		if attempt("wake_punish", ctx, now) then
			return
		end
	end
	if en.blocked == true and en.flatDist <= STRIKE_RANGE + 0.35 then
		if attempt("shove_first", ctx, now) then
			return
		end
		if attempt("shove_poke", ctx, now) then
			return
		end
		if attempt("hook_dash", ctx, now) then
			return
		end
		if attempt("normal_punch_poke", ctx, now) then
			return
		end
		neutralMove(me, en, now)
		return
	end
	if rt.evasiveChar == character and now <= (tonumber(rt.evasiveUntil) or -99) then
		if tryTrackDash(ctx, now, attempt) then
			return
		end
	end
	if en.flatDist <= STRIKE_RANGE and en.blocked ~= true then
		local combo: any = pickCombo(ctx, now, trainingFocusActive())
		if combo ~= nil and attempt(combo.id, ctx, now) then
			return
		end
	end
	if tryTrackDash(ctx, now, attempt) then
		return
	end
	local util: any = pickUtility(ctx, now)
	if util ~= nil and launchable(util, ctx, now) and consume(1) then
		if launchProg(util, { character = rt.lockCharacter }, now) then
			return
		end
	end
	neutralMove(me, en, now)
end

-- ---------------------------------------------------------------------------
-- Learning scores for the UI
-- ---------------------------------------------------------------------------
local ucbScore: any

ucbScore = function(entry: any, totalN: any, c: any)
	local n: any = 0
	local mean: any = 0
	if type(entry) == "table" then
		n = tonumber(entry.n) or 0
		mean = tonumber(entry.mean) or 0
	end
	local logTerm: any = math.log(totalN + 1)
	if n <= 0 then
		return mean + c * math.sqrt(logTerm) + UNTRUSTED_BONUS
	end
	return mean + c * math.sqrt(logTerm / n)
end

local eligibleTotalN: any

eligibleTotalN = function(cxt: any, eligible: any)
	local total: any = 0
	if type(cxt) ~= "table" then
		return 0
	end
	for _, plan in ipairs(eligible) do
		local entry: any = cxt[plan.id]
		if type(entry) == "table" then
			total += tonumber(entry.n) or 0
		end
	end
	return total
end

-- ---------------------------------------------------------------------------
-- Frame callbacks
-- ---------------------------------------------------------------------------
local onHeartbeat: any

onHeartbeat = function(dt: any)
	local now: any = nowFn()
	dt = tonumber(dt) or 0
	if dt < 0 then
		dt = 0
	elseif dt > 0.25 then
		dt = 0.25
	end
	syncConfig()
	local enabled: any = CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true
	if not enabled then
		local ultPending: any = rt.ult ~= nil and (rt.ult.active or rt.ult.engaged or rt.ult.lockAim or rt.ult.buildBias or rt.ult.counterPending)
		if rt.sessionActive or rt.prog ~= nil or #rt.trail > 0 or next(desired) ~= nil or ultPending then
			cancelProg(now, true)
			settleTrail(now)
			resetSession()
			if dirty then
				Brain.save()
			end
		end
	else
		rt.sessionActive = true
		applyIntent()
		perception(now)
		updateStunTracking(now)
		ultTick(now)
		flushTrail(now)
		stepProg(now)
		neutral(now)
		if dirty and updatesSinceSave >= math.max(1, math.floor(tonumber(CONFIG.Brain.SaveEvery) or 20)) then
			if not Brain.save() then
				updatesSinceSave = 0
			end
		end
	end
	rt.uiAcc += dt
	if rt.uiAcc >= UPDATE_INTERVAL then
		rt.uiAcc = 0
		local cb: any = Brain.onUpdate
		if type(cb) == "function" then
			pcall(cb, Brain.getStats())
		end
	end
end

local onRender: any

onRender = function(dt: any)
	aimTick(dt)
	if not state.started then
		return
	end
	local fightCfg: any = CONFIG.Fights
	if fightCfg == nil or fightCfg.Enabled ~= true then
		return
	end
	if rt.prog ~= nil then
		stepProg(nowFn())
	end
end

-- ---------------------------------------------------------------------------
-- Persistence helpers and public API
-- ---------------------------------------------------------------------------
local policyPayload: any

policyPayload = function(decoded: any)
	if type(decoded) ~= "table" then
		return nil
	end
	local payload: any = decoded
	if decoded.format == "ssf-brain-policy" then
		if decoded.version ~= nil and tonumber(decoded.version) ~= 1 then
			return nil
		end
		payload = decoded.payload
	end
	if type(payload) ~= "table" or tonumber(payload.version) ~= 2 then
		return nil
	end
	if type(payload.contexts) ~= "table" or type(payload.stats) ~= "table" then
		return nil
	end
	local rawContexts: any = 0
	for _ in pairs(payload.contexts) do
		rawContexts += 1
	end
	if rawContexts > 0 then
		local _, validContexts = cleanContexts(payload.contexts)
		if validContexts == 0 then
			return nil
		end
	end
	return payload
end

local mergePolicy: any

mergePolicy = function(payload: any): (number, number, number)
	local incoming, incomingCount = cleanContexts(payload.contexts)
	local addedContexts: any = 0
	local mergedPlans: any = 0
	for key, plans in pairs(incoming) do
		local target: any = learned.contexts[key]
		if type(target) ~= "table" then
			if countContexts() < MAX_CONTEXTS then
				learned.contexts[key] = plans
				addedContexts += 1
				for _ in pairs(plans) do
					mergedPlans += 1
				end
			end
		else
			for planId, entry in pairs(plans) do
				local existing: any = target[planId]
				local nIn: any = tonumber(entry.n) or 0
				local mIn: any = tonumber(entry.mean) or 0
				if type(existing) == "table" then
					local nOld: any = tonumber(existing.n) or 0
					local mOld: any = tonumber(existing.mean) or 0
					local total: any = nOld + nIn
					if total > 0 then
						local weighted: any = (nOld * mOld + nIn * mIn) / total
						existing.mean = math.clamp(weighted, -100000, 100000)
						existing.n = math.min(100000000, total)
					end
				else
					target[planId] = { n = math.min(100000000, math.floor(nIn)), mean = math.clamp(mIn, -100000, 100000) }
				end
				mergedPlans += 1
			end
		end
	end
	return addedContexts, mergedPlans, incomingCount
end

function Brain.start()
	if state.started then
		return
	end
	state.started = true
	resetSession()
	if CONFIG.Brain.Training ~= nil then
		state.training = CONFIG.Brain.Training == true
	end
	ensureApm(tonumber(CONFIG.Brain.APMLimit) or 320)
	Brain.load()
	rt.uiAcc = 0
	local autoBlockApi: any = SSF.AutoBlock
	if type(autoBlockApi) == "table" then
		autoBlockApi.onIncoming = onIncoming
		autoBlockApi.onBlocked = onBlocked
	end
	heartbeatConn = RunService.Heartbeat:Connect(onHeartbeat)
	renderConn = RunService.RenderStepped:Connect(onRender)
end

function Brain.stop()
	local now: any = nowFn()
	if heartbeatConn ~= nil then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if renderConn ~= nil then
		renderConn:Disconnect()
		renderConn = nil
	end
	local autoBlockApi: any = SSF.AutoBlock
	if type(autoBlockApi) == "table" then
		if autoBlockApi.onIncoming == onIncoming then
			autoBlockApi.onIncoming = nil
		end
		if autoBlockApi.onBlocked == onBlocked then
			autoBlockApi.onBlocked = nil
		end
	end
	state.started = false
	if CONFIG.Fights ~= nil then
		CONFIG.Fights.Enabled = false
	end
	cancelProg(now, true)
	settleTrail(now)
	resetSession()
	rt.uiAcc = 0
	if dirty then
		Brain.save()
	end
end

function Brain.setEnabled(value: any)
	local on: any = value == true
	if CONFIG.Fights ~= nil then
		CONFIG.Fights.Enabled = on
	end
	if on then
		if not state.started then
			Brain.start()
		end
	else
		local now: any = nowFn()
		cancelProg(now, true)
		settleTrail(now)
		resetSession()
		if dirty then
			Brain.save()
		end
	end
end

function Brain.setTraining(value: any)
	local on: any = value == true
	state.training = on
	if CONFIG.Brain ~= nil then
		CONFIG.Brain.Training = on
	end
end

function Brain.setUltimate(value: any, mode: any)
	local f: any = CONFIG.Fights
	if f == nil then
		return false, "Auto"
	end
	if value ~= nil then
		f.UseUltimate = value == true
		if not f.UseUltimate then
			local now: any = nowFn()
			local u: any = rt.ult
			if u ~= nil then
				if rt.prog ~= nil and rt.active ~= nil and rt.active.ultimate == true then
					cancelProg(now, true)
				end
				u.engaged = false
				u.mode = ""
				u.lockAim = false
				u.buildBias = false
				u.gPending = false
				u.planDone = false
				u.phase = "idle"
				u.castCount = 0
				u.castSkill = ""
				u.counterPending = false
				u.counterUsed = false
				u.counterUntil = -99
				u.counterAt = -99
				u.counterTarget = nil
			end
		end
	end
	if type(mode) == "string" and (mode == "Auto" or mode == "Recover" or mode == "Counter") then
		f.UltimateMode = mode
	end
	return f.UseUltimate == true, tostring(f.UltimateMode or "Auto")
end

function Brain.isEnabled()
	return CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true
end

function Brain.isTraining()
	return state.training == true
end

function Brain.setTargetMode(mode: any, key: any, label: any)
	local targetModeValue: any = "Auto"
	if mode == "Target" then
		targetModeValue = "Target"
	end
	if CONFIG.Fights ~= nil then
		CONFIG.Fights.TargetMode = targetModeValue
		if targetModeValue == "Target" then
			CONFIG.Fights.TargetKey = tostring(key or "")
			CONFIG.Fights.TargetLabel = tostring(label or "")
		else
			CONFIG.Fights.TargetKey = ""
			CONFIG.Fights.TargetLabel = ""
		end
	end
	local now: any = nowFn()
	cancelProg(now, true)
	rt.lockCharacter = nil
	rt.stickyCharacter = nil
	rt.targetSignature = targetModeValue .. "|" .. (targetModeValue == "Target" and tostring(key or "") or "")
	rt.lastTargetName = "none"
	return targetModeValue
end

function Brain.resetLearning()
	local now: any = nowFn()
	cancelProg(now, true)
	settleTrail(now)
	resetSession()
	learned.contexts = {}
	stats = defaultStats()
	updatesSinceSave = 0
	dirty = true
	return Brain.save()
end

function Brain.save()
	local writeFn: any = fsFunction("writefile")
	if writeFn == nil then
		return false
	end
	local okEnc, encoded = pcall(function()
		return HttpService:JSONEncode(buildPayload())
	end)
	if not okEnc or type(encoded) ~= "string" then
		return false
	end
	local makeFn: any = fsFunction("makefolder")
	if makeFn ~= nil then
		pcall(makeFn, FOLDER)
	end
	local okWrite: any = pcall(writeFn, SAVE_PATH, encoded)
	if okWrite then
		dirty = false
		updatesSinceSave = 0
		stats.updatedAt = os.time()
		return true
	end
	return false
end

function Brain.load()
	local decoded: any = readSave(SAVE_PATH)
	if decoded == nil then
		decoded = readSave(LEGACY_PATH)
	end
	if decoded == nil then
		return false
	end
	local changed: any = applyLoaded(decoded)
	if changed then
		dirty = false
		updatesSinceSave = 0
	end
	return changed
end

function Brain.exportPolicy()
	return {
		format = "ssf-brain-policy",
		version = 1,
		exportedAt = os.time(),
		source = SSF.Name,
		scriptVersion = SSF.Version,
		payload = buildPayload(),
	}
end

function Brain.importPolicy(decoded: any, mode: any): (boolean, string)
	local payload: any = policyPayload(decoded)
	if payload == nil then
		return false, "Invalid shared brain data."
	end
	if mode == "replace" then
		if not applyLoaded(payload) then
			return false, "Shared brain data could not be loaded."
		end
		dirty = true
		updatesSinceSave = 0
		Brain.save()
		return true, string.format("Replaced learned policy (%d contexts).", countContexts())
	end
	local addedContexts, mergedPlans, incomingCount = mergePolicy(payload)
	if incomingCount == 0 or mergedPlans == 0 then
		return false, "Shared brain has no learned entries."
	end
	dirty = true
	updatesSinceSave = 0
	Brain.save()
	return true, string.format("Merged %d new contexts and %d plan entries.", addedContexts, mergedPlans)
end

function Brain.isBusy()
	return CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true
end

function Brain.getStats()
	return {
		fights = stats.fights,
		wins = stats.wins,
		losses = stats.losses,
		kills = stats.kills,
		deaths = stats.deaths,
		damageDealt = stats.damageDealt,
		damageTaken = stats.damageTaken,
		totalReward = stats.totalReward,
		avgReward = stats.avgReward,
		plans = #PLANS,
		contextCount = countContexts(),
		lastPlan = stats.lastPlan,
		lastReward = stats.lastReward,
		updatedAt = stats.updatedAt,
		enabled = CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true,
		training = state.training == true,
		activePlan = rt.active ~= nil and rt.active.id or "none",
		activeRole = rt.active ~= nil and rt.active.role or "none",
		moveset = currentMoveset(),
		target = rt.lastTargetName,
		targetMode = targetMode(),
		targetKey = targetKey(),
		targetLabel = tostring((CONFIG.Fights ~= nil and CONFIG.Fights.TargetLabel) or ""),
		enemies = #rt.enemies,
		busy = Brain.isBusy(),
		ultEnabled = CONFIG.Fights ~= nil and CONFIG.Fights.UseUltimate == true,
		ultMode = (CONFIG.Fights ~= nil and tostring(CONFIG.Fights.UltimateMode or "Auto")) or "Auto",
		ultActive = rt.ult ~= nil and rt.ult.active == true,
		ultEngaged = rt.ult ~= nil and rt.ult.engaged == true,
		ultPhase = (rt.ult ~= nil and tostring(rt.ult.phase or "idle")) or "idle",
		ultStrongCount = (rt.ult ~= nil and tonumber(rt.ult.strongCount)) or 0,
		ultReadyHint = false,
		ultCasts = ultStats.casts,
		ultPunches = ultStats.punches,
		ultFlips = ultStats.flips,
		ultCounters = ultStats.counters,
		ultSpares = ultStats.spares,
		ultFinishes = ultStats.finishes,
		ultOutcome = ultStats.outcome,
	}
end

function Brain.getPlanScores()
	local now: any = nowFn()
	local me: any = meView()
	local target: any = resolveTarget()
	local en: any = target ~= nil and target.character ~= nil and enemyView(target.character) or nil
	local ctx: any = buildDecisionCtx(me, en, now)
	local cxt: any = learned.contexts.global
	local c: any = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.06, 0, 3)
	local practiceId: any = practiceTargetId()
	local practicePlan: any = practiceId ~= nil and PLAN_BY_ID[practiceId] or nil
	local practiceUsable: any = practicePlan ~= nil and planEligible(practicePlan, ctx, now)
	local focusOn: any = practiceId == nil and trainingFocusActive()
	local anyFocusedEligible: any = false
	if focusOn then
		for _, plan in ipairs(PLANS) do
			if planFocusAllowed(plan.id) and planEligible(plan, ctx, now) then
				anyFocusedEligible = true
				break
			end
		end
	end
	local out: any = {}
	local eligiblePlans: any = {}
	for _, plan in ipairs(PLANS) do
		local entry: any = nil
		if type(cxt) == "table" then
			entry = cxt[plan.id]
		end
		local plays: any = 0
		local mean: any = 0
		if type(entry) == "table" then
			plays = tonumber(entry.n) or 0
			mean = tonumber(entry.mean) or 0
		end
		local baseEligible: any = planEligible(plan, ctx, now)
		local eligible: any = baseEligible
		if practiceId ~= nil then
			if plan.id == practiceId then
				eligible = baseEligible
			elseif UTILITY_PLANS[plan.id] == true and not practiceUsable then
				eligible = planEligible(plan, ctx, now)
			else
				eligible = false
			end
		elseif focusOn then
			if planFocusAllowed(plan.id) then
				eligible = baseEligible
			elseif UTILITY_PLANS[plan.id] == true and not anyFocusedEligible then
				eligible = planEligible(plan, ctx, now, true)
			else
				eligible = false
			end
		end
		if eligible then
			eligiblePlans[#eligiblePlans + 1] = plan
		end
		out[#out + 1] = {
			id = plan.id,
			name = plan.name,
			plays = plays,
			mean = mean,
			eligible = eligible,
		}
	end
	local totalN: any = eligibleTotalN(cxt, eligiblePlans)
	for _, row in ipairs(out) do
		local entry: any = nil
		if type(cxt) == "table" then
			entry = cxt[row.id]
		end
		row.ucb = ucbScore(entry, totalN, c)
	end
	return out
end

SSF.Brain = Brain
end

-- module: extras.luau
do
-- Extras: persistent preferences, brain sharing, adaptation, practice, exports, recovery, keybind checks
local Extras: any = {}

local httpService: any = SSF.Services.HttpService
local runService: any = SSF.Services.RunService
local teleportService: any = SSF.Services.TeleportService
local World: any = SSF.World
local Input: any = SSF.Input
local Brain: any = SSF.Brain
local Recorder: any = SSF.Recorder
local AutoBlock: any = SSF.AutoBlock
local player: any = SSF.LocalPlayer

local FOLDER: any = "SigmaAndSkibidiFights"
local CONFIG_PATH: any = FOLDER .. "/config_v1.json"
local ADAPT_PATH: any = FOLDER .. "/adapt_v1.json"
local SHARE_PATH: any = FOLDER .. "/brain_shared_v1.json"
local REPLAY_PATH: any = FOLDER .. "/replay_v1.json"
local TELEMETRY_PATH: any = FOLDER .. "/telemetry_v1.json"
local MAX_ADAPT_PROFILES: any = 24
local CONFIG_VERSION: any = 3
local LEGACY_TIMING_FIELDS: any = {
	AutoBlock = {
		"ReactionMin", "ReactionMax", "SlowChance", "SlowExtraMax",
		"MissChance", "HoldJitter", "CounterDelayMin", "CounterDelayMax",
	},
	Brain = { "APMLimit" },
}

local PRACTICE_LIST: any = {
	{ id = "m1_chain_3", label = "M1 x3" },
	{ id = "m1_3_normal", label = "3M1 > Normal Punch" },
	{ id = "m1_2_cp_m1_np", label = "2M1 > CP > M1 > Normal Punch" },
	{ id = "cp_uppercut_normal", label = "CP > Uppercut > Normal Punch" },
	{ id = "uppercut_normal", label = "Uppercut > Normal Punch" },
	{ id = "m1_3_shove", label = "3M1 > Shove > M1" },
	{ id = "m1_3_cp", label = "3M1 > Consecutive Punches" },
	{ id = "downslam_cp", label = "Downslam > Consecutive Punches" },
	{ id = "uppercut_catch_shove", label = "Uppercut > Side Dash > Shove" },
	{ id = "shove_poke", label = "Shove > M1" },
	{ id = "normal_punch_poke", label = "Normal Punch" },
	{ id = "consecutive_punches", label = "Consecutive Punches" },
}
local PRACTICE_BY_ID: any = {}
for _, item in ipairs(PRACTICE_LIST) do
	PRACTICE_BY_ID[item.id] = item
end

local FIGHTS_BOOL: any = { "UseSkills", "UseCombos", "UseTechs", "UseDashes", "UseSideDashes", "AutoAim", "HumanAim", "GuardApproach" }
local FIGHTS_OPT_IN: any = { "UseUltimate" }
local FIGHTS_NUM: any = {
	Aggression = { 0, 1 },
	DashCooldown = { 0.5, 30 },
	SkillCooldown = { 0.5, 30 },
	ForwardDashCooldown = { 0.5, 30 },
	SideDashCooldown = { 0.2, 30 },
	UltimateHealth = { 0.1, 0.85 },
	UltimateFarMin = { 6, 30 },
}
local ULTIMATE_MODE_VALUES: any = { Auto = true, Recover = true, Counter = true }
local SKILL_CD_DEFAULTS: any = { NormalPunch = 20.0, ConsecutivePunches = 15.0, Shove = 10.0, Uppercut = 20.0 }
local SKILL_CD_FIELDS: any = { "NormalPunch", "ConsecutivePunches", "Shove", "Uppercut" }
local BLOCK_BOOL: any = {
	"blockM1", "blockDash", "blockConsecutivePunches",
	"facingCheck", "autoM1", "rotate", "Humanize",
}
local BLOCK_NUM: any = {
	rescale = { 0.25, 2.5 },
	ReactionMin = { 0.04, 1.0 },
	ReactionMax = { 0.05, 1.5 },
	SlowChance = { 0, 0.5 },
	SlowExtraMax = { 0, 0.5 },
	MissChance = { 0, 0.5 },
	HoldJitter = { 0, 0.25 },
	CounterDelayMin = { 0.02, 0.8 },
	CounterDelayMax = { 0.03, 1.0 },
}
local BRAIN_BOOL: any = { "Humanize", "LearnEverything" }
local BRAIN_NUM: any = {
	LearningRate = { 0.001, 1 },
	Exploration = { 0, 1 },
	SaveEvery = { 1, 200 },
	APMLimit = { 30, 1000 },
	PatternWeight = { 0, 2 },
}
local TRAIN_FIELDS: any = { "sideDashes", "dashes", "combos", "normalPunch", "consecutivePunches", "shove", "uppercut" }
local RECORDER_NUM: any = { MaxEvents = { 64, 20000 }, MinSamples = { 1, 20 } }
local EXTRAS_BOOL: any = {
	"AutoPersist", "OpponentAdaptation", "ComboPractice",
	"AutoRecover", "RecoverRejoin", "AutoWake", "KeybindGuard",
}
local EXTRAS_NUM: any = {
	AdaptStrength = { 0, 0.6 },
	RecoverDelay = { 0.5, 15 },
	WakeInterval = { 0.2, 2 },
}

local STYLE_VALUES: any = { Normal = true, Adaptive = true, Defensive = true, Aggressive = true }
local ROTATE_VALUES: any = { BodyGyro = true, Camera = true }
local TAG_VALUES: any = { neutral = true, turtle = true, rush = true, pressure = true }

local PROFILE_ORDER: any = { "balanced", "rush", "turtle", "techlab", "chaos" }
local PROFILE_LABELS: any = {
	balanced = "BALANCED",
	rush = "RUSH",
	turtle = "TURTLE",
	techlab = "TECH LAB",
	chaos = "CHAOS",
	custom = "CUSTOM",
}
local PROFILE_OVERRIDES: any = {
	balanced = {},
	rush = {
		Fights = {
			Style = "Aggressive",
			Aggression = 0.8,
			DashCooldown = 2.5,
			SkillCooldown = 3.0,
			ForwardDashCooldown = 3.5,
			SideDashCooldown = 1.4,
			SkillCooldowns = { NormalPunch = 16.0, ConsecutivePunches = 12.0, Shove = 8.0, Uppercut = 16.0 },
		},
		AutoBlock = {
			ReactionMin = 0.04, ReactionMax = 0.06, SlowChance = 0.01, SlowExtraMax = 0.03,
			MissChance = 0.0, HoldJitter = 0.015, CounterDelayMin = 0.025, CounterDelayMax = 0.05,
		},
		Brain = { LearningRate = 0.45, Exploration = 0.1, APMLimit = 520 },
		Extras = { AdaptStrength = 0.24, AutoWake = true },
	},
	turtle = {
		Fights = {
			Style = "Defensive",
			Aggression = 0.36,
			GuardApproach = true,
			DashCooldown = 4.0,
			SkillCooldown = 5.0,
			ForwardDashCooldown = 6.0,
			SideDashCooldown = 2.4,
		},
		AutoBlock = {
			ReactionMin = 0.05, ReactionMax = 0.085, SlowChance = 0.03, SlowExtraMax = 0.06,
			MissChance = 0.0, HoldJitter = 0.025, CounterDelayMin = 0.04, CounterDelayMax = 0.09,
		},
		Brain = { LearningRate = 0.28, Exploration = 0.04, APMLimit = 340 },
		Extras = { AdaptStrength = 0.22 },
	},
	techlab = {
		Fights = {
			Style = "Adaptive",
			Aggression = 0.5,
			ForwardDashCooldown = 3.2,
			SideDashCooldown = 1.4,
			SkillCooldowns = { NormalPunch = 14.0, ConsecutivePunches = 10.0, Shove = 7.0, Uppercut = 14.0 },
		},
		AutoBlock = {
			ReactionMin = 0.04, ReactionMax = 0.065, SlowChance = 0.015, SlowExtraMax = 0.04,
			MissChance = 0.0, HoldJitter = 0.02, CounterDelayMin = 0.03, CounterDelayMax = 0.065,
		},
		Brain = { LearningRate = 0.5, Exploration = 0.14, APMLimit = 540, LearnEverything = true },
		Extras = { AdaptStrength = 0.24, AutoWake = true },
	},
	chaos = {
		Fights = {
			Style = "Aggressive",
			Aggression = 0.9,
			DashCooldown = 1.8,
			SkillCooldown = 2.0,
			ForwardDashCooldown = 2.2,
			SideDashCooldown = 1.0,
			SkillCooldowns = { NormalPunch = 10.0, ConsecutivePunches = 7.0, Shove = 5.0, Uppercut = 10.0 },
		},
		AutoBlock = {
			ReactionMin = 0.04, ReactionMax = 0.06, SlowChance = 0.01, SlowExtraMax = 0.03,
			MissChance = 0.0, HoldJitter = 0.015, CounterDelayMin = 0.02, CounterDelayMax = 0.04,
		},
		Brain = { LearningRate = 0.65, Exploration = 0.22, APMLimit = 600, LearnEverything = true },
		Extras = {
			AdaptStrength = 0.36,
			ComboPractice = true,
			ComboTarget = "m1_3_normal",
			AutoRecover = true,
			RecoverRejoin = true,
			RecoverDelay = 1.5,
			AutoWake = true,
			WakeInterval = 0.35,
		},
	},
}

local KEY_ORDER: any = { "Toggle", "Gui", "AutoBlock" }
local KEY_DEFAULTS: any = { Toggle = "E", Gui = "RightControl", AutoBlock = "B" }
local KEY_RESERVED: any = { F = true, LeftShift = true, RightShift = true, Escape = true, Unknown = true }
local VALID_KEY_NAMES: any = {}
do
	local ok, items = pcall(function()
		return Enum.KeyCode:GetEnumItems()
	end)
	if ok and type(items) == "table" then
		for _, item in ipairs(items) do
			if item ~= nil and type(item.Name) == "string" then
				VALID_KEY_NAMES[item.Name] = true
			end
		end
	end
end

local started: any = false
local heartbeatConn: any = nil
local charAddedConn: any = nil
local humanoidConn: any = nil
local watchedCharacter: any = nil
local loadedConfig: any = false
local configSavedAt: any = 0
local lastFingerprint: any = ""
local lastConfigCheck: any = 0
local lastKeybindCheck: any = 0
local pendingSaveAt: any = 0
local savingConfig: any = false
local applyingProfile: any = false
local shareInfo: any = { action = "idle", message = "No export yet.", at = 0, path = SHARE_PATH }
local exportInfo: any = { action = "idle", message = "No export yet.", at = 0 }

local adapt: any = {
	profiles = {},
	currentKey = "",
	currentTag = "neutral",
	stickyCharacter = nil,
	samples = 0,
	lastSampleAt = 0,
	lastUpdatedAt = 0,
	lastSaveAt = 0,
	dirty = false,
}
local practice: any = {
	target = "m1_chain_3",
	reps = 0,
	landed = 0,
	lastResult = "idle",
	lastDealt = 0,
	lastAt = 0,
}
local recovery: any = {
	deaths = 0,
	recoveries = 0,
	wakes = 0,
	rejoinAttempts = 0,
	status = "idle",
	diedAt = 0,
	awaitingRespawn = false,
	pendingRejoinAt = 0,
	rejoinTries = 0,
	rejoinInFlight = false,
	rejoinToken = 0,
	wakeAt = 0,
	nextWakeAt = 0,
	wakeAttempts = 0,
	wasStunned = false,
	lastWakeAt = 0,
}

local MAX_REJOIN_ATTEMPTS: any = 3

local fsFunction: any

fsFunction = function(name: any): any
	local ok, fn = pcall(function()
		if type(_G) == "table" then
			local f: any = _G[name]
			if type(f) == "function" then
				return f
			end
		end
		if type(getgenv) == "function" then
			local g: any = getgenv()
			if type(g) == "table" then
				local f: any = g[name]
				if type(f) == "function" then
					return f
				end
			end
		end
		return nil
	end)
	if ok and type(fn) == "function" then
		return fn
	end
	return nil
end

local encodeJson: any

encodeJson = function(value: any): any
	local ok, encoded = pcall(function()
		return httpService:JSONEncode(value)
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return nil
end

local decodeJson: any

decodeJson = function(text: any): any
	if type(text) ~= "string" or #text == 0 or #text > 2000000 then
		return nil
	end
	local ok, decoded = pcall(function()
		return httpService:JSONDecode(text)
	end)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return nil
end

local readTextFile: any

readTextFile = function(path: any): any
	local readFn: any = fsFunction("readfile")
	if readFn == nil then
		return nil
	end
	local isFn: any = fsFunction("isfile")
	if isFn ~= nil then
		local okExists, exists = pcall(isFn, path)
		if not okExists or exists ~= true then
			return nil
		end
	end
	local ok, raw = pcall(readFn, path)
	if ok and type(raw) == "string" and #raw > 0 then
		return raw
	end
	return nil
end

local writeTextFile: any

writeTextFile = function(path: any, text: any): boolean
	if type(text) ~= "string" then
		return false
	end
	local writeFn: any = fsFunction("writefile")
	if writeFn == nil then
		return false
	end
	local makeFn: any = fsFunction("makefolder")
	if makeFn ~= nil then
		pcall(makeFn, FOLDER)
	end
	local ok: any = pcall(writeFn, path, text)
	return ok == true
end

local readJsonFile: any

readJsonFile = function(path: any): any
	local raw: any = readTextFile(path)
	if raw == nil then
		return nil
	end
	return decodeJson(raw)
end

local writeJsonFile: any

writeJsonFile = function(path: any, value: any): (boolean, string)
	local encoded: any = encodeJson(value)
	if encoded == nil then
		return false, "JSON encode failed."
	end
	if writeTextFile(path, encoded) then
		return true, path
	end
	return false, "File access is not enabled."
end

local clipboardWrite: any

clipboardWrite = function(text: any): boolean
	local fn: any = fsFunction("setclipboard")
	if fn == nil then
		return false
	end
	local ok: any = pcall(fn, text)
	return ok == true
end

local clipboardRead: any

clipboardRead = function(): any
	local fn: any = fsFunction("getclipboard")
	if fn == nil then
		return nil
	end
	local ok, text = pcall(fn)
	if ok and type(text) == "string" then
		return text
	end
	return nil
end

local finiteNumber: any

finiteNumber = function(value: any, lo: any, hi: any, fallback: any): number
	local n: any = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return math.clamp(n, lo, hi)
end

local cleanString: any

cleanString = function(value: any, fallback: any, maxLength: any): string
	if type(value) ~= "string" then
		return fallback
	end
	if #value == 0 or #value > maxLength then
		return fallback
	end
	return value
end

local niceName: any

niceName = function(value: any): string
	if type(value) ~= "string" then
		return "enemy"
	end
	local cleaned: any = string.gsub(value, "[%c]", " ")
	cleaned = string.sub(cleaned, 1, 40)
	if cleaned == "" then
		return "enemy"
	end
	return cleaned
end

local isValidKeyName: any

isValidKeyName = function(name: any): boolean
	if type(name) ~= "string" or #name == 0 or #name > 32 or KEY_RESERVED[name] then
		return false
	end
	if next(VALID_KEY_NAMES) ~= nil then
		return VALID_KEY_NAMES[name] == true
	end
	return string.match(name, "^[%w_]+$") ~= nil
end

local isUsableOrUnbound: any

isUsableOrUnbound = function(name: any): boolean
	return name == "" or isValidKeyName(name)
end

local capturePreferences: any

capturePreferences = function(source: any): any
	local src: any = type(source) == "table" and source or CONFIG
	local out: any = {
		Fights = { SkillCooldowns = {} },
		AutoBlock = {},
		Brain = { TrainTypes = {} },
		Recorder = {},
		Keys = {},
		Extras = {},
	}
	local fights: any = type(src.Fights) == "table" and src.Fights or CONFIG.Fights
	local block: any = type(src.AutoBlock) == "table" and src.AutoBlock or CONFIG.AutoBlock
	local brain: any = type(src.Brain) == "table" and src.Brain or CONFIG.Brain
	local rec: any = type(src.Recorder) == "table" and src.Recorder or CONFIG.Recorder
	local keys: any = type(src.Keys) == "table" and src.Keys or CONFIG.Keys
	local extras: any = type(src.Extras) == "table" and src.Extras or CONFIG.Extras

	local moveset: any = cleanString(fights.Moveset, "StrongestHero", 32)
	if moveset ~= "StrongestHero" and moveset ~= "Auto" then
		moveset = "StrongestHero"
	end
	out.Fights.Moveset = moveset
	local style: any = cleanString(fights.Style, "Normal", 16)
	out.Fights.Style = STYLE_VALUES[style] and style or "Normal"
	local ultMode: any = cleanString(fights.UltimateMode, "Auto", 16)
	out.Fights.UltimateMode = ULTIMATE_MODE_VALUES[ultMode] and ultMode or "Auto"
	for _, field in ipairs(FIGHTS_BOOL) do
		out.Fights[field] = fights[field] ~= false
	end
	for _, field in ipairs(FIGHTS_OPT_IN) do
		out.Fights[field] = fights[field] == true
	end
	for field, range in pairs(FIGHTS_NUM) do
		out.Fights[field] = finiteNumber(fights[field], range[1], range[2], range[1])
	end
	local skillCfg: any = type(fights.SkillCooldowns) == "table" and fights.SkillCooldowns or {}
	for _, field in ipairs(SKILL_CD_FIELDS) do
		out.Fights.SkillCooldowns[field] = finiteNumber(skillCfg[field], 0.5, 90, SKILL_CD_DEFAULTS[field])
	end

	for _, field in ipairs(BLOCK_BOOL) do
		out.AutoBlock[field] = block[field] ~= false
	end
	for field, range in pairs(BLOCK_NUM) do
		out.AutoBlock[field] = finiteNumber(block[field], range[1], range[2], range[1])
	end
	local rotate: any = cleanString(block.rotateMethod, "BodyGyro", 16)
	out.AutoBlock.rotateMethod = ROTATE_VALUES[rotate] and rotate or "BodyGyro"

	for _, field in ipairs(BRAIN_BOOL) do
		out.Brain[field] = brain[field] ~= false
	end
	for field, range in pairs(BRAIN_NUM) do
		out.Brain[field] = finiteNumber(brain[field], range[1], range[2], range[1])
	end
	out.Brain.AimStyle = cleanString(brain.AimStyle, "Human", 24)
	local trainTypes: any = type(brain.TrainTypes) == "table" and brain.TrainTypes or {}
	for _, field in ipairs(TRAIN_FIELDS) do
		out.Brain.TrainTypes[field] = trainTypes[field] ~= false
	end

	for field, range in pairs(RECORDER_NUM) do
		out.Recorder[field] = math.floor(finiteNumber(rec[field], range[1], range[2], range[1]))
	end

	for _, target in ipairs(KEY_ORDER) do
		out.Keys[target] = cleanString(keys[target], KEY_DEFAULTS[target], 32)
	end

	for _, field in ipairs(EXTRAS_BOOL) do
		out.Extras[field] = extras[field] ~= false
	end
	for field, range in pairs(EXTRAS_NUM) do
		out.Extras[field] = finiteNumber(extras[field], range[1], range[2], range[1])
	end
	local profile: any = cleanString(extras.ActiveProfile, "custom", 24)
	if profile ~= "custom" and not PROFILE_LABELS[profile] then
		profile = "custom"
	end
	out.Extras.ActiveProfile = profile
	local combo: any = cleanString(extras.ComboTarget, "m1_chain_3", 32)
	out.Extras.ComboTarget = PRACTICE_BY_ID[combo] ~= nil and combo or "m1_chain_3"
	return out
end

local applyPreferences: any

applyPreferences = function(raw: any): boolean
	if type(raw) ~= "table" then
		return false
	end
	local changed: any = false
	if type(raw.Fights) == "table" then
		local f: any = raw.Fights
		if type(f.Moveset) == "string" and #f.Moveset > 0 and #f.Moveset <= 32 then
			local moveset: any = f.Moveset
			if moveset ~= "StrongestHero" and moveset ~= "Auto" then
				moveset = "StrongestHero"
			end
			if CONFIG.Fights.Moveset ~= moveset then
				CONFIG.Fights.Moveset = moveset
				changed = true
			end
		end
		if type(f.Style) == "string" and STYLE_VALUES[f.Style] and CONFIG.Fights.Style ~= f.Style then
			CONFIG.Fights.Style = f.Style
			changed = true
		end
		if type(f.UltimateMode) == "string" and ULTIMATE_MODE_VALUES[f.UltimateMode] and CONFIG.Fights.UltimateMode ~= f.UltimateMode then
			CONFIG.Fights.UltimateMode = f.UltimateMode
			changed = true
		end
		for _, field in ipairs(FIGHTS_BOOL) do
			if type(f[field]) == "boolean" and CONFIG.Fights[field] ~= f[field] then
				CONFIG.Fights[field] = f[field]
				changed = true
			end
		end
		for _, field in ipairs(FIGHTS_OPT_IN) do
			if type(f[field]) == "boolean" and CONFIG.Fights[field] ~= f[field] then
				CONFIG.Fights[field] = f[field]
				changed = true
			end
		end
		for field, range in pairs(FIGHTS_NUM) do
			if type(f[field]) == "number" then
				local v: any = finiteNumber(f[field], range[1], range[2], CONFIG.Fights[field])
				if CONFIG.Fights[field] ~= v then
					CONFIG.Fights[field] = v
					changed = true
				end
			end
		end
		if type(f.SkillCooldowns) == "table" then
			for _, field in ipairs(SKILL_CD_FIELDS) do
				local value: any = f.SkillCooldowns[field]
				if type(value) == "number" then
					local v: any = finiteNumber(value, 0.5, 90, CONFIG.Fights.SkillCooldowns[field])
					if CONFIG.Fights.SkillCooldowns[field] ~= v then
						CONFIG.Fights.SkillCooldowns[field] = v
						changed = true
					end
				end
			end
		end
	end
	if type(raw.AutoBlock) == "table" then
		local b: any = raw.AutoBlock
		for _, field in ipairs(BLOCK_BOOL) do
			if type(b[field]) == "boolean" and CONFIG.AutoBlock[field] ~= b[field] then
				CONFIG.AutoBlock[field] = b[field]
				changed = true
			end
		end
		for field, range in pairs(BLOCK_NUM) do
			if type(b[field]) == "number" then
				local v: any = finiteNumber(b[field], range[1], range[2], CONFIG.AutoBlock[field])
				if CONFIG.AutoBlock[field] ~= v then
					CONFIG.AutoBlock[field] = v
					changed = true
				end
			end
		end
		if type(b.rotateMethod) == "string" and ROTATE_VALUES[b.rotateMethod] and CONFIG.AutoBlock.rotateMethod ~= b.rotateMethod then
			CONFIG.AutoBlock.rotateMethod = b.rotateMethod
			changed = true
		end
	end
	if type(raw.Brain) == "table" then
		local br: any = raw.Brain
		for _, field in ipairs(BRAIN_BOOL) do
			if type(br[field]) == "boolean" and CONFIG.Brain[field] ~= br[field] then
				CONFIG.Brain[field] = br[field]
				changed = true
			end
		end
		for field, range in pairs(BRAIN_NUM) do
			if type(br[field]) == "number" then
				local v: any = finiteNumber(br[field], range[1], range[2], CONFIG.Brain[field])
				if CONFIG.Brain[field] ~= v then
					CONFIG.Brain[field] = v
					changed = true
				end
			end
		end
		if type(br.AimStyle) == "string" and #br.AimStyle > 0 and #br.AimStyle <= 24 and CONFIG.Brain.AimStyle ~= br.AimStyle then
			CONFIG.Brain.AimStyle = br.AimStyle
			changed = true
		end
		if type(br.TrainTypes) == "table" then
			if type(CONFIG.Brain.TrainTypes) ~= "table" then
				CONFIG.Brain.TrainTypes = {}
			end
			for _, field in ipairs(TRAIN_FIELDS) do
				if type(br.TrainTypes[field]) == "boolean" and CONFIG.Brain.TrainTypes[field] ~= br.TrainTypes[field] then
					CONFIG.Brain.TrainTypes[field] = br.TrainTypes[field]
					changed = true
				end
			end
		end
	end
	if type(raw.Recorder) == "table" then
		for field, range in pairs(RECORDER_NUM) do
			if type(raw.Recorder[field]) == "number" then
				local v: any = math.floor(finiteNumber(raw.Recorder[field], range[1], range[2], CONFIG.Recorder[field]))
				if CONFIG.Recorder[field] ~= v then
					CONFIG.Recorder[field] = v
					changed = true
				end
			end
		end
	end
	if type(raw.Keys) == "table" then
		for _, target in ipairs(KEY_ORDER) do
			local value: any = raw.Keys[target]
			if type(value) == "string" and #value <= 32 and CONFIG.Keys[target] ~= value then
				CONFIG.Keys[target] = value
				changed = true
			end
		end
	end
	if type(raw.Extras) == "table" then
		local ex: any = raw.Extras
		for _, field in ipairs(EXTRAS_BOOL) do
			if type(ex[field]) == "boolean" and CONFIG.Extras[field] ~= ex[field] then
				CONFIG.Extras[field] = ex[field]
				changed = true
			end
		end
		for field, range in pairs(EXTRAS_NUM) do
			if type(ex[field]) == "number" then
				local v: any = finiteNumber(ex[field], range[1], range[2], CONFIG.Extras[field])
				if CONFIG.Extras[field] ~= v then
					CONFIG.Extras[field] = v
					changed = true
				end
			end
		end
		if type(ex.ActiveProfile) == "string" and PROFILE_LABELS[ex.ActiveProfile] and CONFIG.Extras.ActiveProfile ~= ex.ActiveProfile then
			CONFIG.Extras.ActiveProfile = ex.ActiveProfile
			changed = true
		end
		if type(ex.ComboTarget) == "string" and PRACTICE_BY_ID[ex.ComboTarget] ~= nil and CONFIG.Extras.ComboTarget ~= ex.ComboTarget then
			CONFIG.Extras.ComboTarget = ex.ComboTarget
			changed = true
		end
	end
	return changed
end

local keybindGuardOn: any

keybindGuardOn = function(): boolean
	return CONFIG.Extras == nil or CONFIG.Extras.KeybindGuard ~= false
end

local hasActiveMaster: any

hasActiveMaster = function(): boolean
	return (CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true) or (CONFIG.AutoBlock ~= nil and CONFIG.AutoBlock.Enabled == true)
end

local clearAdaptCurrent: any

clearAdaptCurrent = function()
	adapt.currentKey = ""
	adapt.currentTag = "neutral"
	adapt.stickyCharacter = nil
end

local forceMastersOff: any

forceMastersOff = function()
	CONFIG.Fights.Enabled = false
	CONFIG.AutoBlock.Enabled = false
	CONFIG.Brain.Training = false
	CONFIG.Brain.LearnFromMe = false
	CONFIG.Recorder.Enabled = false
end

local preferencesFingerprint: any

preferencesFingerprint = function(): string
	local prefs: any = capturePreferences(CONFIG)
	prefs.Extras.ActiveProfile = "fixed"
	local encoded: any = encodeJson(prefs)
	return encoded or ""
end

local enforceKeybinds: any

enforceKeybinds = function(): number
	if type(CONFIG.Keys) ~= "table" then
		CONFIG.Keys = {}
	end
	local used: any = {}
	local fixed: any = 0
	for _, target in ipairs(KEY_ORDER) do
		local name: any = CONFIG.Keys[target]
		if not isValidKeyName(name) or used[name] == true then
			local fallback: any = KEY_DEFAULTS[target] or ""
			if used[fallback] == true or not isValidKeyName(fallback) then
				fallback = ""
			end
			if CONFIG.Keys[target] ~= fallback then
				fixed += 1
			end
			CONFIG.Keys[target] = fallback
			name = fallback
		end
		if name ~= "" then
			used[name] = true
		end
	end
	return fixed
end

local profileWithOverrides: any

profileWithOverrides = function(id: any): any
	local prefs: any = capturePreferences(SSF.Defaults)
	local overrides: any = PROFILE_OVERRIDES[id]
	if type(overrides) == "table" then
		for section, values in pairs(overrides) do
			if type(prefs[section]) == "table" and type(values) == "table" then
				for key, value in pairs(values) do
					if type(value) == "table" and type(prefs[section][key]) == "table" then
						for nestedKey, nestedValue in pairs(value) do
							prefs[section][key][nestedKey] = nestedValue
						end
					else
						prefs[section][key] = value
					end
				end
			end
		end
	end
	prefs.Extras.ActiveProfile = id
	return prefs
end

function Extras.getProfiles()
	local out: any = {}
	for _, id in ipairs(PROFILE_ORDER) do
		out[#out + 1] = { id = id, label = PROFILE_LABELS[id] or id }
	end
	return out
end

function Extras.profileLabel(id: any): string
	if type(id) == "string" then
		return PROFILE_LABELS[id] or "CUSTOM"
	end
	return "CUSTOM"
end

function Extras.saveConfig(): boolean
	if savingConfig then
		return false
	end
	savingConfig = true
	local payload: any = {
		format = "ssf-config",
		version = CONFIG_VERSION,
		savedAt = os.time(),
		scriptVersion = SSF.Version,
		preferences = capturePreferences(CONFIG),
	}
	local ok: any = writeJsonFile(CONFIG_PATH, payload)
	savingConfig = false
	if ok then
		configSavedAt = payload.savedAt
		lastFingerprint = preferencesFingerprint()
		pendingSaveAt = 0
		return true
	end
	return false
end

local migratePreferences: any

migratePreferences = function(raw: any, version: any): any
	if type(raw) ~= "table" then
		return raw
	end
	if version ~= nil and version >= CONFIG_VERSION then
		return raw
	end
	local out: any = {}
	for section, values in pairs(raw) do
		out[section] = values
	end
	if type(raw.Fights) == "table" then
		local fightsCopy: any = {}
		for key, value in pairs(raw.Fights) do
			fightsCopy[key] = value
		end
		if (tonumber(version) or 0) < 3 then
			fightsCopy.UseUltimate = nil
		end
		out.Fights = fightsCopy
	end
	for section, fields in pairs(LEGACY_TIMING_FIELDS) do
		local src: any = raw[section]
		if type(src) == "table" then
			local copy: any = {}
			for key, value in pairs(src) do
				copy[key] = value
			end
			for _, field in ipairs(fields) do
				copy[field] = nil
			end
			out[section] = copy
		end
	end
	return out
end

function Extras.loadConfig(): boolean
	local decoded: any = readJsonFile(CONFIG_PATH)
	local loaded: any = false
	if type(decoded) == "table" and type(decoded.preferences) == "table" then
		local version: any = tonumber(decoded.version) or 0
		applyPreferences(migratePreferences(decoded.preferences, version))
		loaded = true
		configSavedAt = tonumber(decoded.savedAt) or 0
	end
	forceMastersOff()
	if keybindGuardOn() then
		enforceKeybinds()
	end
	loadedConfig = loaded
	lastFingerprint = preferencesFingerprint()
	return loaded
end

function Extras.resetPreferences(): boolean
	applyingProfile = true
	applyPreferences(capturePreferences(SSF.Defaults))
	CONFIG.Extras.ActiveProfile = "custom"
	forceMastersOff()
	if keybindGuardOn() then
		enforceKeybinds()
	end
	applyingProfile = false
	lastFingerprint = preferencesFingerprint()
	Extras.saveConfig()
	return true
end

function Extras.applyProfile(id: any): (boolean, string)
	if type(id) ~= "string" or not PROFILE_LABELS[id] or id == "custom" then
		return false, "Unknown profile."
	end
	applyingProfile = true
	local prefs: any = profileWithOverrides(id)
	for _, target in ipairs(KEY_ORDER) do
		prefs.Keys[target] = CONFIG.Keys[target]
	end
	applyPreferences(prefs)
	CONFIG.Keys = CONFIG.Keys or {}
	for _, target in ipairs(KEY_ORDER) do
		CONFIG.Keys[target] = prefs.Keys[target]
	end
	forceMastersOff()
	if keybindGuardOn() then
		enforceKeybinds()
	end
	applyingProfile = false
	lastFingerprint = preferencesFingerprint()
	Extras.saveConfig()
	return true, "Applied " .. (PROFILE_LABELS[id] or id) .. " profile. Masters stay off."
end

function Extras.getConfigInfo()
	local readFn: any = fsFunction("readfile")
	local writeFn: any = fsFunction("writefile")
	return {
		path = CONFIG_PATH,
		loaded = loadedConfig,
		available = readFn ~= nil and writeFn ~= nil,
		autoPersist = CONFIG.Extras.AutoPersist ~= false,
		profile = CONFIG.Extras.ActiveProfile or "custom",
		profileLabel = Extras.profileLabel(CONFIG.Extras.ActiveProfile),
		savedAt = configSavedAt,
	}
end

function Extras.setAutoPersist(value: any): boolean
	CONFIG.Extras.AutoPersist = value == true
	if CONFIG.Extras.AutoPersist then
		Extras.saveConfig()
	end
	return CONFIG.Extras.AutoPersist
end

local saveAdaptation: any

saveAdaptation = function(): boolean
	local payload: any = {
		format = "ssf-adapt",
		version = 1,
		savedAt = os.time(),
		profiles = adapt.profiles,
	}
	local ok: any = writeJsonFile(ADAPT_PATH, payload)
	if ok then
		adapt.lastSaveAt = os.clock()
		adapt.dirty = false
	end
	return ok
end

local loadAdaptation: any

loadAdaptation = function(): boolean
	local decoded: any = readJsonFile(ADAPT_PATH)
	if type(decoded) ~= "table" or type(decoded.profiles) ~= "table" then
		return false
	end
	local clean: any = {}
	local count: any = 0
	for key, raw in pairs(decoded.profiles) do
		if count >= MAX_ADAPT_PROFILES then
			break
		end
		if type(key) == "string" and #key > 0 and #key <= 40 and type(raw) == "table" then
			local tag: any = tostring(raw.tag or "neutral")
			if not TAG_VALUES[tag] then
				tag = "neutral"
			end
			clean[key] = {
				samples = math.floor(finiteNumber(raw.samples, 0, 1000000, 0)),
				blockRate = finiteNumber(raw.blockRate, 0, 1, 0),
				dashRate = finiteNumber(raw.dashRate, 0, 1, 0),
				pressureRate = finiteNumber(raw.pressureRate, 0, 1, 0),
				closeRate = finiteNumber(raw.closeRate, 0, 1, 0),
				stunRate = finiteNumber(raw.stunRate, 0, 1, 0),
				tag = tag,
				lastSeen = math.floor(finiteNumber(raw.lastSeen, 0, 4102444800, 0)),
			}
			count += 1
		end
	end
	adapt.profiles = clean
	adapt.dirty = false
	return true
end

local resolveAdaptTarget: any

resolveAdaptTarget = function(): any
	local fightCfg: any = CONFIG.Fights
	if fightCfg == nil then
		return nil
	end
	if fightCfg.TargetMode == "Target" then
		adapt.stickyCharacter = nil
		local key: any = tostring(fightCfg.TargetKey or "")
		if key == "" then
			return nil
		end
		local ok, target = pcall(World.findByKey, key)
		if ok and type(target) == "table" and target.alive == true then
			return target
		end
		return nil
	end
	local ok, target = pcall(World.bestTarget, true, adapt.stickyCharacter)
	if ok and type(target) == "table" then
		adapt.stickyCharacter = target.character
		return target
	end
	adapt.stickyCharacter = nil
	return nil
end

local targetClosingSpeed: any

targetClosingSpeed = function(target: any): number
	if type(target) ~= "table" or target.position == nil or target.velocity == nil then
		return 0
	end
	local okMe, me = pcall(World.me)
	if not okMe or type(me) ~= "table" or me.position == nil or me.velocity == nil then
		return 0
	end
	local tx: any = tonumber(target.position.X)
	local tz: any = tonumber(target.position.Z)
	local mx: any = tonumber(me.position.X)
	local mz: any = tonumber(me.position.Z)
	if tx == nil or tz == nil or mx == nil or mz == nil then
		return 0
	end
	local dx: any = tx - mx
	local dz: any = tz - mz
	local dist: any = math.sqrt(dx * dx + dz * dz)
	if dist < 0.05 then
		return 0
	end
	local tvx: any = tonumber(target.velocity.X) or 0
	local tvz: any = tonumber(target.velocity.Z) or 0
	local mvx: any = tonumber(me.velocity.X) or 0
	local mvz: any = tonumber(me.velocity.Z) or 0
	return -(((tvx - mvx) * dx + (tvz - mvz) * dz) / dist)
end

local ensureAdaptProfile: any

ensureAdaptProfile = function(name: any): any
	local key: any = niceName(name)
	local profile: any = adapt.profiles[key]
	if type(profile) == "table" then
		return profile, key
	end
	local count: any = 0
	local oldestKey: any = nil
	local oldestSeen: any = math.huge
	for existingKey, item in pairs(adapt.profiles) do
		count += 1
		local seen: any = tonumber(item.lastSeen) or 0
		if seen < oldestSeen then
			oldestSeen = seen
			oldestKey = existingKey
		end
	end
	if count >= MAX_ADAPT_PROFILES and oldestKey ~= nil then
		adapt.profiles[oldestKey] = nil
	end
	profile = {
		samples = 0,
		blockRate = 0,
		dashRate = 0,
		pressureRate = 0,
		closeRate = 0,
		stunRate = 0,
		tag = "neutral",
		lastSeen = os.time(),
	}
	adapt.profiles[key] = profile
	return profile, key
end

local classifyAdapt: any

classifyAdapt = function(profile: any): string
	local blocking: any = tonumber(profile.blockRate) or 0
	local dashing: any = tonumber(profile.dashRate) or 0
	local pressure: any = tonumber(profile.pressureRate) or 0
	local close: any = tonumber(profile.closeRate) or 0
	if blocking >= 0.38 then
		return "turtle"
	end
	if dashing >= 0.22 or close >= 0.55 then
		return "rush"
	end
	if pressure >= 0.45 then
		return "pressure"
	end
	return "neutral"
end

local sampleOpponent: any

sampleOpponent = function(now: any)
	if CONFIG.Extras.OpponentAdaptation ~= true then
		clearAdaptCurrent()
		return
	end
	if CONFIG.Fights == nil or CONFIG.Fights.Enabled ~= true then
		clearAdaptCurrent()
		return
	end
	local target: any = resolveAdaptTarget()
	if target == nil then
		clearAdaptCurrent()
		return
	end
	if now - adapt.lastSampleAt < 0.45 then
		return
	end
	adapt.lastSampleAt = now
	local label: any = target.label
	if type(label) ~= "string" or label == "" then
		label = target.name
	end
	if type(label) ~= "string" or label == "" then
		label = "enemy"
	end
	local profile, key = ensureAdaptProfile(label)
	local alpha: any = 0.12
	local distance: any = tonumber(target.flatDistance) or tonumber(target.distance) or 999
	local closing: any = targetClosingSpeed(target)
	local blocking: any = target.blocking == true and 1 or 0
	local dashing: any = target.dashing == true and 1 or 0
	local pressure: any = (distance <= 11 and (dashing == 1 or closing >= 12)) and 1 or 0
	local close: any = distance <= 6 and 1 or 0
	local stunned: any = target.stunned == true and 1 or 0
	profile.blockRate += alpha * (blocking - profile.blockRate)
	profile.dashRate += alpha * (dashing - profile.dashRate)
	profile.pressureRate += alpha * (pressure - profile.pressureRate)
	profile.closeRate += alpha * (close - profile.closeRate)
	profile.stunRate += alpha * (stunned - profile.stunRate)
	profile.samples = math.min(1000000, (tonumber(profile.samples) or 0) + 1)
	profile.tag = classifyAdapt(profile)
	profile.lastSeen = os.time()
	adapt.currentKey = key
	adapt.currentTag = profile.tag
	adapt.samples += 1
	adapt.lastUpdatedAt = profile.lastSeen
	adapt.dirty = true
end

function Extras.adaptBias(planId: any, _ctx: any): number
	if type(planId) ~= "string" then
		return 0
	end
	local cfg: any = CONFIG.Extras
	if cfg == nil or cfg.OpponentAdaptation ~= true then
		return 0
	end
	local strength: any = math.clamp(tonumber(cfg.AdaptStrength) or 0.18, 0, 0.6)
	if strength <= 0 or adapt.currentKey == "" then
		return 0
	end
	local profile: any = adapt.profiles[adapt.currentKey]
	if type(profile) ~= "table" or (tonumber(profile.samples) or 0) < 2 then
		return 0
	end
	local b: any = 0
	local tag: any = profile.tag
	if tag == "turtle" then
		if planId == "downslam_cp" then
			b += 0.22
		elseif planId == "forward_dash" then
			b += 0.12
		elseif planId == "shove_poke" then
			b += 0.08
		elseif planId == "side_catch" then
			b += 0.06
		elseif planId == "consecutive_punches" then
			b -= 0.08
		elseif planId == "m1_chain_3" then
			b -= 0.04
		end
	elseif tag == "rush" then
		if planId == "side_evade" then
			b += 0.16
		elseif planId == "uppercut_normal" then
			b += 0.12
		elseif planId == "cp_uppercut_normal" then
			b += 0.08
		elseif planId == "m1_3_shove" then
			b += 0.06
		elseif planId == "m1_chain_3" then
			b += 0.05
		elseif planId == "forward_dash" then
			b -= 0.06
		end
	elseif tag == "pressure" then
		if planId == "side_catch" then
			b += 0.14
		elseif planId == "side_evade" then
			b += 0.12
		elseif planId == "retreat_guard" then
			b += 0.04
		elseif planId == "m1_chain_3" then
			b += 0.04
		end
	else
		if planId == "forward_dash" then
			b += 0.05
		elseif planId == "m1_chain_3" then
			b += 0.04
		end
	end
	if planId == "downslam_cp" then
		b += (tonumber(profile.blockRate) or 0) * 0.18
	elseif planId == "uppercut_normal" then
		b += (tonumber(profile.dashRate) or 0) * 0.16
	end
	return math.clamp(b * (strength / 0.18), -0.55, 0.55)
end

function Extras.getAdaptStats()
	local count: any = 0
	local list: any = {}
	for name, profile in pairs(adapt.profiles) do
		if type(profile) == "table" then
			count += 1
			list[#list + 1] = {
				name = name,
				tag = profile.tag,
				samples = profile.samples,
				blockRate = profile.blockRate,
				dashRate = profile.dashRate,
				pressureRate = profile.pressureRate,
				closeRate = profile.closeRate,
				lastSeen = profile.lastSeen,
			}
		end
	end
	for i = 1, #list - 1 do
		local bestIndex: any = i
		local bestSeen: any = tonumber(list[i].lastSeen) or 0
		for j = i + 1, #list do
			local seen: any = tonumber(list[j].lastSeen) or 0
			if seen > bestSeen then
				bestIndex = j
				bestSeen = seen
			end
		end
		if bestIndex ~= i then
			list[i], list[bestIndex] = list[bestIndex], list[i]
		end
	end
	return {
		enabled = CONFIG.Extras.OpponentAdaptation == true,
		strength = tonumber(CONFIG.Extras.AdaptStrength) or 0.18,
		tracked = count,
		currentName = adapt.currentKey ~= "" and adapt.currentKey or "none",
		currentTag = adapt.currentTag or "neutral",
		samples = adapt.samples,
		profiles = list,
		lastUpdatedAt = adapt.lastUpdatedAt,
	}
end

function Extras.resetAdaptation()
	adapt.profiles = {}
	clearAdaptCurrent()
	adapt.currentTag = "neutral"
	adapt.samples = 0
	adapt.lastUpdatedAt = 0
	adapt.dirty = true
	local ok: any = saveAdaptation()
	return ok
end

function Extras.setAdaptationEnabled(value: any): boolean
	CONFIG.Extras.OpponentAdaptation = value == true
	if not CONFIG.Extras.OpponentAdaptation then
		clearAdaptCurrent()
	end
	return CONFIG.Extras.OpponentAdaptation
end

local currentPracticeTarget: any

currentPracticeTarget = function(): string
	local target: any = CONFIG.Extras.ComboTarget
	if type(target) == "string" and PRACTICE_BY_ID[target] ~= nil then
		return target
	end
	CONFIG.Extras.ComboTarget = "m1_chain_3"
	return "m1_chain_3"
end

function Extras.practiceTarget(): any
	if CONFIG.Extras.ComboPractice ~= true then
		return nil
	end
	return currentPracticeTarget()
end

function Extras.getPracticeStats()
	local id: any = currentPracticeTarget()
	local item: any = PRACTICE_BY_ID[id]
	local reps: any = math.max(0, practice.reps)
	local landed: any = math.max(0, practice.landed)
	local rate: any = reps > 0 and landed / reps or 0
	return {
		enabled = CONFIG.Extras.ComboPractice == true,
		targetId = id,
		label = item and item.label or id,
		reps = reps,
		landed = landed,
		rate = rate,
		lastResult = practice.lastResult,
		lastDealt = practice.lastDealt,
		lastAt = practice.lastAt,
		targetCount = #PRACTICE_LIST,
	}
end

function Extras.setPracticeEnabled(value: any): boolean
	CONFIG.Extras.ComboPractice = value == true
	return CONFIG.Extras.ComboPractice
end

function Extras.setPracticeTarget(id: any): boolean
	if type(id) ~= "string" or PRACTICE_BY_ID[id] == nil then
		return false
	end
	CONFIG.Extras.ComboTarget = id
	practice.reps = 0
	practice.landed = 0
	practice.lastResult = "idle"
	practice.lastDealt = 0
	practice.lastAt = 0
	return true
end

function Extras.cyclePracticeTarget(): string
	local current: any = currentPracticeTarget()
	local found: any = 1
	for index, item in ipairs(PRACTICE_LIST) do
		if item.id == current then
			found = index
			break
		end
	end
	local nextIndex: any = (found % #PRACTICE_LIST) + 1
	Extras.setPracticeTarget(PRACTICE_LIST[nextIndex].id)
	return PRACTICE_LIST[nextIndex].id
end

function Extras.resetPractice()
	practice.reps = 0
	practice.landed = 0
	practice.lastResult = "idle"
	practice.lastDealt = 0
	practice.lastAt = 0
	return true
end

function Extras.notePlanLaunched(planId: any)
	if CONFIG.Extras.ComboPractice ~= true or planId ~= currentPracticeTarget() then
		return
	end
	practice.reps += 1
	practice.lastAt = os.clock()
	practice.lastResult = "running"
end

function Extras.notePlanSettled(planId: any, dealt: any, _taken: any)
	if CONFIG.Extras.ComboPractice ~= true or planId ~= currentPracticeTarget() then
		return
	end
	local damage: any = tonumber(dealt) or 0
	practice.lastDealt = damage
	practice.lastAt = os.clock()
	if damage > 0 then
		practice.landed += 1
		practice.lastResult = "landed"
	else
		practice.lastResult = "missed"
	end
end

local contextStats: any

contextStats = function(policy: any): (number, number)
	local contexts: any = 0
	local entries: any = 0
	if type(policy) ~= "table" then
		return 0, 0
	end
	local payload: any = policy.format == "ssf-brain-policy" and policy.payload or policy
	if type(payload) ~= "table" or type(payload.contexts) ~= "table" then
		return 0, 0
	end
	for _, plans in pairs(payload.contexts) do
		if type(plans) == "table" then
			contexts += 1
			for _ in pairs(plans) do
				entries += 1
			end
		end
	end
	return contexts, entries
end

function Extras.exportBrain(): (boolean, string)
	if type(Brain.exportPolicy) ~= "function" then
		return false, "Brain export is unavailable."
	end
	local okCall, policy = pcall(Brain.exportPolicy)
	if not okCall or type(policy) ~= "table" then
		return false, "Brain export failed."
	end
	local encoded: any = encodeJson(policy)
	if encoded == nil then
		return false, "Brain JSON encode failed."
	end
	local okFile: any = writeJsonFile(SHARE_PATH, policy)
	local okClip: any = clipboardWrite(encoded)
	if not okFile and not okClip then
		return false, "Export unavailable: no file or clipboard access."
	end
	local contexts, entries = contextStats(policy)
	local message: any = string.format("Brain exported: %d contexts, %d entries (%s).", contexts, entries, okFile and "file" or "clipboard")
	shareInfo = { action = "export", message = message, at = os.time(), path = SHARE_PATH }
	return true, message
end

local importCandidates: any

importCandidates = function(path: any): { any }
	local list: any = {}
	local fileValue: any = readJsonFile(path)
	if type(fileValue) == "table" then
		list[#list + 1] = { source = "file", decoded = fileValue }
	end
	local clipValue: any = decodeJson(clipboardRead())
	if type(clipValue) == "table" then
		list[#list + 1] = { source = "clipboard", decoded = clipValue }
	end
	return list
end

local fallbackReason: any

fallbackReason = function(okCall: any, message: any): string
	if okCall and type(message) == "string" and message ~= "" then
		return message
	end
	return "Import failed."
end

function Extras.importBrain(mode: any): (boolean, string)
	if type(Brain.importPolicy) ~= "function" then
		return false, "Brain import is unavailable."
	end
	local candidates: any = importCandidates(SHARE_PATH)
	if #candidates == 0 then
		return false, "No shared brain file or clipboard JSON found."
	end
	local importMode: any = mode == "replace" and "replace" or "merge"
	local lastReason: any = "Brain import failed."
	for _, candidate in ipairs(candidates) do
		local okCall, success, message = pcall(Brain.importPolicy, candidate.decoded, importMode)
		if okCall and success == true then
			local text: any = tostring(message or "Brain imported.")
			shareInfo = { action = "import_" .. importMode, message = text .. " (" .. candidate.source .. ")", at = os.time(), path = SHARE_PATH }
			return true, text
		end
		lastReason = fallbackReason(okCall, message)
	end
	return false, lastReason
end

function Extras.getShareInfo()
	return {
		path = shareInfo.path,
		action = shareInfo.action,
		message = shareInfo.message,
		at = shareInfo.at,
	}
end

function Extras.exportReplay(): (boolean, string)
	if type(Recorder.exportReplay) ~= "function" then
		return false, "Replay export is unavailable."
	end
	local okCall, replay = pcall(Recorder.exportReplay)
	if not okCall or type(replay) ~= "table" then
		return false, "Replay export failed."
	end
	local encoded: any = encodeJson(replay)
	if encoded == nil then
		return false, "Replay JSON encode failed."
	end
	local okFile: any = writeJsonFile(REPLAY_PATH, replay)
	local okClip: any = clipboardWrite(encoded)
	if not okFile and not okClip then
		return false, "Export unavailable: no file or clipboard access."
	end
	local count: any = tonumber(replay.eventCount) or 0
	local message: any = string.format("Replay exported: %d inputs, %.1fs (%s).", count, tonumber(replay.duration) or 0, okFile and "file" or "clipboard")
	exportInfo = { action = "replay", message = message, at = os.time() }
	return true, message
end

function Extras.importReplay(): (boolean, string)
	if type(Recorder.importReplay) ~= "function" then
		return false, "Replay import is unavailable."
	end
	local candidates: any = importCandidates(REPLAY_PATH)
	if #candidates == 0 then
		return false, "No replay file or clipboard JSON found."
	end
	local lastReason: any = "Replay import failed."
	for _, candidate in ipairs(candidates) do
		local okCall, success, message = pcall(Recorder.importReplay, candidate.decoded)
		if okCall and success == true then
			local text: any = tostring(message or "Replay imported.") .. " (" .. candidate.source .. ")"
			exportInfo = { action = "replay_import", message = text, at = os.time() }
			return true, text
		end
		lastReason = fallbackReason(okCall, message)
	end
	return false, lastReason
end

local safeCall: any

safeCall = function(target: any, method: any, ...: any): any
	if type(target) ~= "table" or type(target[method]) ~= "function" then
		return nil
	end
	local ok, value = pcall(target[method], ...)
	if ok then
		return value
	end
	return nil
end

function Extras.exportTelemetry(): (boolean, string)
	local telemetry: any = {
		format = "ssf-telemetry",
		version = 1,
		exportedAt = os.time(),
		scriptVersion = SSF.Version,
		scriptName = SSF.Name,
		config = capturePreferences(CONFIG),
		runtime = {
			fights = CONFIG.Fights.Enabled == true,
			autoBlock = CONFIG.AutoBlock.Enabled == true,
			training = CONFIG.Brain.Training == true,
			profile = CONFIG.Extras.ActiveProfile or "custom",
		},
		brain = safeCall(Brain, "getStats") or {},
		planScores = safeCall(Brain, "getPlanScores") or {},
		recorder = safeCall(Recorder, "getStats") or {},
		autoblock = safeCall(AutoBlock, "getStats") or {},
		adaptation = Extras.getAdaptStats(),
		practice = Extras.getPracticeStats(),
		recovery = Extras.getRecoveryStats(),
		keybinds = Extras.keybindReport(),
		exports = {
			share = Extras.getShareInfo(),
			last = { action = exportInfo.action, message = exportInfo.message, at = exportInfo.at },
		},
	}
	local encoded: any = encodeJson(telemetry)
	if encoded == nil then
		return false, "Telemetry JSON encode failed."
	end
	local okFile: any = writeJsonFile(TELEMETRY_PATH, telemetry)
	local okClip: any = clipboardWrite(encoded)
	if not okFile and not okClip then
		return false, "Export unavailable: no file or clipboard access."
	end
	local message: any = "Telemetry exported (" .. (okFile and "file" or "clipboard") .. ")."
	exportInfo = { action = "telemetry", message = message, at = os.time() }
	return true, message
end

function Extras.getExportInfo()
	return {
		action = exportInfo.action,
		message = exportInfo.message,
		at = exportInfo.at,
		configPath = CONFIG_PATH,
		adaptPath = ADAPT_PATH,
		sharePath = SHARE_PATH,
		replayPath = REPLAY_PATH,
		telemetryPath = TELEMETRY_PATH,
	}
end

function Extras.keybindReport()
	local report: {[string]: any} = {
		valid = true,
		conflicts = {},
		invalid = {},
		bindings = {},
		summary = "Keybinds clear.",
	}
	local byKey: any = {}
	for _, target in ipairs(KEY_ORDER) do
		local name: any = CONFIG.Keys and CONFIG.Keys[target]
		report.bindings[target] = name or ""
		if not isUsableOrUnbound(name) then
			report.valid = false
			report.invalid[#report.invalid + 1] = target
		elseif name ~= "" then
			byKey[name] = byKey[name] or {}
			table.insert(byKey[name], target)
		end
	end
	for key, targets in pairs(byKey) do
		if #targets > 1 then
			report.valid = false
			report.conflicts[#report.conflicts + 1] = { key = key, targets = targets }
		end
	end
	table.sort(report.conflicts, function(a: any, b: any): boolean
		return tostring(a.key) < tostring(b.key)
	end)
	if not report.valid then
		if #report.conflicts > 0 then
			local parts: any = {}
			for _, conflict in ipairs(report.conflicts) do
				parts[#parts + 1] = table.concat(conflict.targets, " + ") .. " -> " .. tostring(conflict.key)
			end
			report.summary = "CONFLICT: " .. table.concat(parts, "; ")
		elseif #report.invalid > 0 then
			report.summary = "INVALID: " .. table.concat(report.invalid, ", ")
		end
	end
	return report
end

function Extras.fixKeybindConflicts(): (number, string)
	local fixed: any = enforceKeybinds()
	if fixed > 0 then
		Extras.saveConfig()
		return fixed, string.format("Fixed %d keybind conflict%s.", fixed, fixed == 1 and "" or "s")
	end
	return 0, "Keybinds already clear."
end

local clearRejoinState: any

clearRejoinState = function()
	recovery.pendingRejoinAt = 0
	recovery.rejoinTries = 0
	recovery.rejoinInFlight = false
	recovery.rejoinToken += 1
end

local clearWakeState: any

clearWakeState = function()
	recovery.wakeAt = 0
	recovery.nextWakeAt = 0
	recovery.wakeAttempts = 0
	recovery.wasStunned = false
end

function Extras.getRecoveryStats()
	return {
		autoRecover = CONFIG.Extras.AutoRecover == true,
		rejoin = CONFIG.Extras.RecoverRejoin == true,
		autoWake = CONFIG.Extras.AutoWake == true,
		recoverDelay = tonumber(CONFIG.Extras.RecoverDelay) or 2.5,
		wakeInterval = tonumber(CONFIG.Extras.WakeInterval) or 0.55,
		deaths = recovery.deaths,
		recoveries = recovery.recoveries,
		wakes = recovery.wakes,
		rejoinAttempts = recovery.rejoinAttempts,
		rejoinTries = recovery.rejoinTries,
		rejoinInFlight = recovery.rejoinInFlight,
		maxRejoinAttempts = MAX_REJOIN_ATTEMPTS,
		awaitingRespawn = recovery.awaitingRespawn,
		status = recovery.status,
		diedAt = recovery.diedAt,
	}
end

function Extras.setAutoRecover(value: any): boolean
	CONFIG.Extras.AutoRecover = value == true
	if not CONFIG.Extras.AutoRecover then
		local wasRecovering: any = recovery.awaitingRespawn or recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0
		recovery.awaitingRespawn = false
		clearRejoinState()
		if wasRecovering and started then
			recovery.status = "idle"
		end
	end
	return CONFIG.Extras.AutoRecover
end

function Extras.setRecoverRejoin(value: any): boolean
	CONFIG.Extras.RecoverRejoin = value == true
	if not CONFIG.Extras.RecoverRejoin then
		local wasRejoining: any = recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0
		clearRejoinState()
		if wasRejoining and started then
			if CONFIG.Extras.AutoRecover == true and recovery.awaitingRespawn then
				recovery.status = "waiting respawn"
			else
				recovery.status = "idle"
			end
		end
	end
	return CONFIG.Extras.RecoverRejoin
end

function Extras.setAutoWake(value: any): boolean
	CONFIG.Extras.AutoWake = value == true
	if not CONFIG.Extras.AutoWake then
		clearWakeState()
	end
	return CONFIG.Extras.AutoWake
end

function Extras.wakeNow(): boolean
	if Input == nil or type(Input.tapKey) ~= "function" then
		return false
	end
	local ok: any = pcall(Input.tapKey, Enum.KeyCode.Space, 0.05)
	if ok then
		recovery.wakes += 1
		recovery.lastWakeAt = os.clock()
		recovery.status = "manual wake tap"
		return true
	end
	return false
end

local humanoidOf: any

humanoidOf = function(character: any): any
	if character == nil then
		return nil
	end
	local ok, hum = pcall(function()
		return character:FindFirstChildOfClass("Humanoid")
	end)
	if ok and hum ~= nil then
		return hum
	end
	return nil
end

local onCharacterDied: any

onCharacterDied = function()
	local now: any = os.clock()
	recovery.deaths += 1
	recovery.diedAt = now
	recovery.wakeAttempts = 0
	recovery.wasStunned = false
	if CONFIG.Extras.AutoRecover == true then
		recovery.awaitingRespawn = true
		if CONFIG.Extras.RecoverRejoin == true then
			recovery.pendingRejoinAt = now + math.clamp(tonumber(CONFIG.Extras.RecoverDelay) or 2.5, 0.5, 15)
			recovery.status = "recover queued"
		else
			recovery.status = "waiting respawn"
		end
	else
		recovery.status = "died"
	end
end

local watchCharacter: any

watchCharacter = function(character: any)
	watchedCharacter = character
	if humanoidConn ~= nil then
		humanoidConn:Disconnect()
		humanoidConn = nil
	end
	if character == nil then
		return
	end
	local hum: any = humanoidOf(character)
	if hum ~= nil then
		humanoidConn = hum.Died:Connect(function()
			if started and watchedCharacter == character then
				onCharacterDied()
			end
		end)
	end
	if started and CONFIG.Extras.AutoWake == true and hasActiveMaster() then
		recovery.wakeAt = os.clock() + 0.35
	end
end

local onCharacterAdded: any

onCharacterAdded = function(character: any)
	if not started then
		return
	end
	local wasAwaiting: any = recovery.awaitingRespawn
	local wasPending: any = recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0
	recovery.awaitingRespawn = false
	clearRejoinState()
	clearWakeState()
	watchCharacter(character)
	if wasAwaiting and CONFIG.Extras.AutoRecover == true then
		recovery.recoveries += 1
		recovery.status = "recovered"
	elseif wasAwaiting or wasPending then
		recovery.status = "respawned"
	end
end

local runAutoRejoin: any

runAutoRejoin = function()
	if recovery.rejoinInFlight then
		return
	end
	if recovery.rejoinTries >= MAX_REJOIN_ATTEMPTS then
		recovery.status = "rejoin failed"
		recovery.pendingRejoinAt = 0
		return
	end
	recovery.rejoinTries += 1
	recovery.rejoinAttempts += 1
	recovery.rejoinInFlight = true
	recovery.rejoinToken += 1
	local token: any = recovery.rejoinToken
	local attempt: any = recovery.rejoinTries
	recovery.status = string.format("rejoin attempt %d/%d", attempt, MAX_REJOIN_ATTEMPTS)
	task.spawn(function()
		local ok: any = pcall(function()
			teleportService:Teleport(game.PlaceId, player)
		end)
		if not started or token ~= recovery.rejoinToken then
			return
		end
		recovery.rejoinInFlight = false
		if ok then
			recovery.rejoinTries = 0
			recovery.pendingRejoinAt = 0
			recovery.status = "rejoin sent"
		elseif recovery.rejoinTries >= MAX_REJOIN_ATTEMPTS then
			recovery.pendingRejoinAt = 0
			recovery.status = "rejoin failed"
		else
			local delay: any = math.clamp(tonumber(CONFIG.Extras.RecoverDelay) or 2.5, 0.5, 15)
			recovery.pendingRejoinAt = os.clock() + delay
			recovery.status = "rejoin retry queued"
		end
	end)
end

local processRecovery: any

processRecovery = function(now: any)
	if CONFIG.Extras.AutoRecover ~= true or CONFIG.Extras.RecoverRejoin ~= true then
		if recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0 then
			clearRejoinState()
		end
	elseif recovery.pendingRejoinAt > 0 and now >= recovery.pendingRejoinAt then
		recovery.pendingRejoinAt = 0
		runAutoRejoin()
	end
	if CONFIG.Extras.AutoWake ~= true or not hasActiveMaster() then
		clearWakeState()
		return
	end
	if recovery.wakeAt > 0 and now >= recovery.wakeAt then
		recovery.wakeAt = 0
		Extras.wakeNow()
	end
	local me: any = safeCall(World, "me")
	local character: any = me and me.character or player.Character
	if character == nil then
		recovery.wasStunned = false
		recovery.wakeAttempts = 0
		recovery.nextWakeAt = 0
		return
	end
	local stunned: any = false
	local okStun, value = pcall(World.isStunned, character)
	if okStun and value == true then
		stunned = true
	end
	if stunned then
		if not recovery.wasStunned then
			recovery.wasStunned = true
			recovery.wakeAttempts = 0
			recovery.nextWakeAt = 0
		end
		local interval: any = math.clamp(tonumber(CONFIG.Extras.WakeInterval) or 0.55, 0.2, 2)
		if recovery.wakeAttempts < 4 and now >= recovery.nextWakeAt then
			recovery.wakeAttempts += 1
			recovery.nextWakeAt = now + interval
			Extras.wakeNow()
		end
	else
		recovery.wasStunned = false
		recovery.wakeAttempts = 0
		recovery.nextWakeAt = 0
	end
end

local onHeartbeat: any

onHeartbeat = function()
	if not started then
		return
	end
	local now: any = os.clock()
	processRecovery(now)
	sampleOpponent(now)
	if now - lastKeybindCheck >= 1.0 then
		lastKeybindCheck = now
		if keybindGuardOn() and not applyingProfile then
			enforceKeybinds()
		end
	end
	if now - lastConfigCheck >= 0.8 then
		lastConfigCheck = now
		local autoPersist: any = CONFIG.Extras.AutoPersist ~= false
		if autoPersist and not applyingProfile then
			local fp: any = preferencesFingerprint()
			if fp ~= "" and fp ~= lastFingerprint then
				lastFingerprint = fp
				if CONFIG.Extras.ActiveProfile ~= "custom" then
					CONFIG.Extras.ActiveProfile = "custom"
				end
				pendingSaveAt = now + 0.8
			end
		end
		if pendingSaveAt > 0 and now >= pendingSaveAt then
			pendingSaveAt = 0
			if autoPersist then
				Extras.saveConfig()
			end
		end
	end
	if adapt.dirty and now - adapt.lastSaveAt >= 5 then
		saveAdaptation()
	end
end

function Extras.start()
	if started then
		return
	end
	started = true
	lastConfigCheck = 0
	lastKeybindCheck = 0
	Extras.loadConfig()
	loadAdaptation()
	watchCharacter(player.Character)
	charAddedConn = player.CharacterAdded:Connect(onCharacterAdded)
	heartbeatConn = runService.Heartbeat:Connect(onHeartbeat)
end

function Extras.stop()
	if not started then
		return
	end
	started = false
	if heartbeatConn ~= nil then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if charAddedConn ~= nil then
		charAddedConn:Disconnect()
		charAddedConn = nil
	end
	if humanoidConn ~= nil then
		humanoidConn:Disconnect()
		humanoidConn = nil
	end
	watchedCharacter = nil
	recovery.awaitingRespawn = false
	clearRejoinState()
	clearWakeState()
	recovery.status = "idle"
	lastConfigCheck = 0
	lastKeybindCheck = 0
	if adapt.dirty then
		saveAdaptation()
	end
	if CONFIG.Extras.AutoPersist ~= false or pendingSaveAt > 0 then
		Extras.saveConfig()
	end
	pendingSaveAt = 0
end

function Extras.destroy()
	Extras.stop()
end

SSF.Extras = Extras
end

-- module: gui.luau
do
-- Gui: blackflash-style control panel for SigmaAndSkibidi Fights
local Gui: any = {}

local PAL: {[string]: any} = {
	Base = Color3.fromRGB(8, 9, 12),
	BaseDeep = Color3.fromRGB(5, 6, 8),
	Surface = Color3.fromRGB(15, 17, 22),
	SurfaceHi = Color3.fromRGB(21, 23, 30),
	SurfaceTop = Color3.fromRGB(28, 31, 40),
	PanelTint = Color3.fromRGB(23, 15, 19),
	Raised = Color3.fromRGB(24, 27, 34),
	RaisedHover = Color3.fromRGB(34, 37, 47),
	Accent = Color3.fromRGB(255, 45, 63),
	AccentHover = Color3.fromRGB(255, 92, 102),
	AccentSoft = Color3.fromRGB(255, 130, 136),
	AccentDeep = Color3.fromRGB(158, 18, 34),
	AccentTint = Color3.fromRGB(40, 14, 19),
	Ember = Color3.fromRGB(255, 122, 61),
	Text = Color3.fromRGB(242, 239, 235),
	Muted = Color3.fromRGB(156, 158, 170),
	Dim = Color3.fromRGB(118, 122, 138),
	Stroke = Color3.fromRGB(43, 46, 58),
	StrokeSoft = Color3.fromRGB(26, 28, 37),
	Edge = Color3.fromRGB(38, 42, 55),
	Success = Color3.fromRGB(92, 220, 160),
	White = Color3.fromRGB(255, 255, 255),
}

local FONT_HEAD: any = "__ssf_head"
local FONT_BODY: any = "__ssf_body"
local FONT_BOLD: any = "__ssf_bold"

local RAJDHANI: any = (function(): Enum.Font?
	local ok, item = pcall(function()
		local enumAny: any = Enum.Font
		if enumAny.Rajdhani ~= nil then
			return enumAny.Rajdhani
		end
		return enumAny:FromName("Rajdhani")
	end)
	if ok and typeof(item) == "EnumItem" then
		return item :: Enum.Font
	end
	return nil
end)()

local resolveFont: any

resolveFont = function(marker: string): (Enum.Font, Enum.FontWeight?)
	if RAJDHANI ~= nil then
		if marker == FONT_HEAD then
			return RAJDHANI, Enum.FontWeight.SemiBold
		elseif marker == FONT_BOLD then
			return RAJDHANI, Enum.FontWeight.Bold
		end
		return RAJDHANI, Enum.FontWeight.Regular
	end
	if marker == FONT_HEAD then
		return Enum.Font.Oswald, nil
	elseif marker == FONT_BOLD then
		return Enum.Font.GothamBold, nil
	end
	return Enum.Font.Gotham, nil
end

local TWEEN_PRESS: any = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_UP: any = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_FAST: any = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_MED: any = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_PAGE: any = TweenInfo.new(0.22, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
local TWEEN_NAV: any = TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)

local PAGE_ORDER: any = { home = 1, main = 2, block = 3, brain = 4, extras = 5, settings = 6 }
local PAGE_Y: any = { home = 32, main = 74, block = 116, brain = 158, extras = 200, settings = 242 }

local KEY_LABELS: any = {
	MouseButton1 = "LMB",
	MouseButton2 = "RMB",
	MouseButton3 = "MMB",
	RightControl = "R-CTRL",
	LeftControl = "L-CTRL",
	RightAlt = "R-ALT",
	LeftAlt = "L-ALT",
	Backquote = "backtick",
	Backspace = "BKSP",
	CapsLock = "CAPS",
	PageUp = "PGUP",
	PageDown = "PGDN",
	Insert = "INS",
	Delete = "DEL",
	Home = "HOME",
	End = "END",
	Return = "ENTER",
	KeypadEnter = "KP ENTER",
}

local TARGET_NAMES: any = {
	Toggle = "Toggle Engine",
	Gui = "Show / Hide GUI",
	AutoBlock = "Auto Block",
}

local RESERVED_KEYS: any = {
	[Enum.KeyCode.Unknown] = true,
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.F] = true,
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
}

local keyLabel: any

keyLabel = function(name: any): string
	if type(name) ~= "string" or name == "" then
		return "--"
	end
	local mapped: any = KEY_LABELS[name]
	if mapped then
		return mapped
	end
	return name
end

local targetName: any

targetName = function(target: string): string
	return TARGET_NAMES[target] or target
end

local pingMilliseconds: any

pingMilliseconds = function(): number
	local pingItem: any = nil
	local okStats, perf = pcall(function()
		return (Stats :: any).PerformanceStats
	end)
	if okStats and perf then
		pingItem = perf.Ping or perf.NetworkPingStat
	end
	if pingItem then
		local okRead, value = pcall(function()
			return pingItem:GetValue()
		end)
		if okRead then
			local n: any = tonumber(value)
			if n then
				return math.max(0, math.floor(n + 0.5))
			end
		end
	end
	return 0
end

local pingColor: any

pingColor = function(ms: number): Color3
	if ms <= 0 then
		return PAL.Dim
	end
	if ms <= 65 then
		return PAL.Success
	end
	if ms <= 130 then
		return PAL.Ember
	end
	return PAL.Accent
end

local pingText: any

pingText = function(ms: number): string
	if ms <= 0 then
		return "-- ms"
	end
	return string.format("%d ms", ms)
end

local formatReward: any

formatReward = function(value: any): string
	local n: any = tonumber(value) or 0
	if math.abs(n) < 0.005 then
		n = 0
	end
	return string.format("%+.2f", n)
end

local formatCount: any

formatCount = function(value: any): string
	local n: any = tonumber(value) or 0
	if math.abs(n) >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	end
	if math.abs(n) >= 10000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n + 0.5))
end

local roundValue: any

roundValue = function(value: any): number
	local n: any = tonumber(value) or 0
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

local truncate: any

truncate = function(text: string, limit: number): string
	if #text <= limit then
		return text
	end
	return string.sub(text, 1, math.max(0, limit - 3)) .. "..."
end

local new: any

new = function(className: string, props: any?, parent: Instance?): any
	local inst: any = Instance.new(className)
	local target: any = parent
	if props then
		local hasWeight: any = props.FontWeight ~= nil
		for k, v in pairs(props) do
			if k ~= "Parent" then
				if k == "Font" and type(v) == "string" then
					local font, weight = resolveFont(v)
					local okFont: any = pcall(function()
						inst.Font = font
					end)
					if not okFont then
						pcall(function()
							inst.Font = Enum.Font.SourceSans
						end)
					end
					if weight ~= nil and not hasWeight then
						pcall(function()
							inst.FontWeight = weight
						end)
					end
				else
					local ok: any = pcall(function()
						inst[k] = v
					end)
					if not ok then
						pcall(function()
							inst[k] = nil
						end)
					end
				end
			end
		end
		if target == nil and props.Parent ~= nil then
			target = props.Parent
		end
	end
	if target ~= nil then
		inst.Parent = target
	end
	return inst
end

local rounded: any

rounded = function(inst: Instance, radius: number): any
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end

local stroke: any

stroke = function(inst: Instance, color: Color3, thickness: number?, transparency: number?): any
	return new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	}, inst)
end

local paintGradient: any

paintGradient = function(inst: Instance, colorA: Color3, colorB: Color3, rotation: number?): any
	return new("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 0,
	}, inst)
end

local padding: any

padding = function(inst: Instance, left: number, right: number, top: number?, bottom: number?): any
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, left),
		PaddingRight = UDim.new(0, right),
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
	}, inst)
end

local makeLabel: any

makeLabel = function(props: any?): any
	local base: {[string]: any} = {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BODY,
		Text = "",
		TextColor3 = PAL.Text,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 5,
	}
	if props then
		for k, v in pairs(props) do
			base[k] = v
		end
	end
	return new("TextLabel", base)
end

local makeButton: any

makeButton = function(props: any?): any
	local base: {[string]: any} = {
		AutoButtonColor = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BODY,
		Text = "",
		TextColor3 = PAL.Text,
		TextSize = 12,
		ZIndex = 5,
	}
	if props then
		for k, v in pairs(props) do
			base[k] = v
		end
	end
	return new("TextButton", base)
end

local track: any

track = function(ctx: any, signal: any, callback: any): any
	local connection: any = signal:Connect(callback)
	ctx.connections[#ctx.connections + 1] = connection
	return connection
end

local addRefresher: any

addRefresher = function(ctx: any, fn: any)
	ctx.refreshers[#ctx.refreshers + 1] = fn
end

local addSheen: any

addSheen = function(ctx: any, parent: Instance, zIndex: number, radius: number): any
	local sheen: any = new("Frame", {
		Name = "Sheen",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ZIndex = zIndex,
	}, parent)
	rounded(sheen, math.max(1, radius - 2))
	local sheenGradient: any = new("UIGradient", {
		Offset = Vector2.new(-0.9, 0),
		Rotation = 115,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.34, 1),
			NumberSequenceKeypoint.new(0.5, 0.974),
			NumberSequenceKeypoint.new(0.66, 1),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, sheen)
	ctx.sheens[#ctx.sheens + 1] = sheenGradient
	return sheen
end

local makePanel: any

makePanel = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any?): any
	opts = opts or {}
	local tinted: any = opts.tinted == true
	local radius: any = opts.radius or 8
	local zIndex: any = opts.zIndex or 1
	local frame: any = new("Frame", {
		Name = opts.name or "Panel",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		ZIndex = zIndex,
	}, parent)
	rounded(frame, radius)
	stroke(frame, PAL.Edge, 1)
	if tinted then
		paintGradient(frame, Color3.fromRGB(54, 21, 28), Color3.fromRGB(10, 10, 14), 90)
	else
		paintGradient(frame, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
	end
	addSheen(ctx, frame, zIndex + 1, radius)
	new("Frame", {
		Name = "Gloss",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = zIndex + 2,
	}, frame)
	return frame
end

local addRail: any

addRail = function(parent: Instance, height: number): any
	local rail: any = new("Frame", {
		Name = "Rail",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(3, height),
		ZIndex = 4,
	}, parent)
	paintGradient(rail, PAL.AccentHover, PAL.AccentDeep, 90)
	return rail
end

local addDivider: any

addDivider = function(parent: Instance, x: number, y: number, w: number, color: Color3?): any
	return new("Frame", {
		Name = "Divider",
		Active = false,
		BackgroundColor3 = color or PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, 1),
		ZIndex = 4,
	}, parent)
end

local makeVectorIcon: any

makeVectorIcon = function(parent: Instance, size: number, id: string, zIndex: number?, color: Color3?): any
	local root: any = new("Frame", {
		Name = "VectorIcon_" .. id,
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(size, size),
		ZIndex = zIndex or 5,
	}, parent)
	local scale: any = size / 24
	local z: any = zIndex or 5
	local parts: any = {}
	local add: any
	add = function(cx: number, cy: number, w: number, h: number, rot: number?, radius: number?)
		local part: any = new("Frame", {
			Name = "Part",
			Active = false,
			BackgroundColor3 = color or PAL.Muted,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx * scale, cy * scale),
			Size = UDim2.fromOffset(math.max(1, w * scale), math.max(1, h * scale)),
			Rotation = rot or 0,
			ZIndex = z + 1,
		}, root)
		if radius and radius > 0 then
			rounded(part, math.max(1, radius * scale))
		end
		parts[#parts + 1] = part
		return part
	end
	local polar: any
	polar = function(cx: number, cy: number, dist: number, angleDeg: number, w: number, h: number)
		local rad: any = math.rad(angleDeg)
		add(cx + math.cos(rad) * dist, cy + math.sin(rad) * dist, w, h, angleDeg, 0.8)
	end

	if id == "home" then
		add(8.0, 7.6, 10.8, 2.0, -41, 1.0)
		add(16.0, 7.6, 10.8, 2.0, 41, 1.0)
		add(6.0, 15.0, 2.0, 9.6, 0, 1.0)
		add(18.0, 15.0, 2.0, 9.6, 0, 1.0)
		add(12.0, 19.5, 14.0, 2.0, 0, 1.0)
		add(12.0, 16.2, 2.4, 6.6, 0, 1.0)
	elseif id == "main" then
		add(12.0, 6.0, 12.0, 2.0, 0, 1.0)
		add(12.0, 18.0, 12.0, 2.0, 0, 1.0)
		add(6.0, 12.0, 2.0, 12.0, 0, 1.0)
		add(18.0, 12.0, 2.0, 12.0, 0, 1.0)
		add(12.0, 2.4, 2.0, 2.6, 0, 0.8)
		add(12.0, 21.6, 2.0, 2.6, 0, 0.8)
		add(2.4, 12.0, 2.6, 2.0, 0, 0.8)
		add(21.6, 12.0, 2.6, 2.0, 0, 0.8)
		add(12.0, 12.0, 3.8, 3.8, 45, 1.0)
	elseif id == "block" then
		add(12.0, 4.6, 9.6, 2.0, 0, 1.0)
		add(7.0, 6.55, 4.6, 2.0, -58.4, 1.0)
		add(17.0, 6.55, 4.6, 2.0, 58.4, 1.0)
		add(5.8, 12.4, 2.0, 8.0, 0, 1.0)
		add(18.2, 12.4, 2.0, 8.0, 0, 1.0)
		add(8.9, 18.5, 8.0, 2.0, 38.9, 1.0)
		add(15.1, 18.5, 8.0, 2.0, -38.9, 1.0)
		add(10.5, 13.3, 3.2, 2.0, 50.7, 0.8)
		add(13.4, 11.9, 6.6, 2.0, -51.3, 0.8)
	elseif id == "brain" then
		add(12.1, 7.2, 11.9, 1.8, 3.9, 0.9)
		add(9.1, 12.2, 12.3, 1.8, 61.8, 0.9)
		add(15.0, 12.6, 11.7, 1.8, -59.0, 0.9)
		add(6.2, 6.8, 4.8, 4.8, 0, 2.4)
		add(18.0, 7.6, 4.4, 4.4, 0, 2.2)
		add(12.0, 17.6, 5.0, 5.0, 0, 2.5)
	elseif id == "settings" then
		for index = 0, 7 do
			polar(12.0, 12.0, 7.9, index * 45, 3.0, 3.2)
		end
		add(12.0, 12.0, 12.8, 12.8, 0, 6.4)
		add(12.0, 12.0, 6.2, 6.2, 0, 3.1)
		add(12.0, 12.0, 2.8, 2.8, 0, 1.4)
	elseif id == "extras" then
		add(10.2, 4.8, 3.0, 5.4, 0, 1.0)
		add(12.0, 2.6, 6.6, 1.8, 0, 0.9)
		add(7.9, 12.75, 11.5, 2.0, -66.3, 1.0)
		add(16.1, 12.75, 11.5, 2.0, 66.3, 1.0)
		add(12.0, 19.6, 10.6, 2.0, 0, 1.0)
		add(12.0, 15.2, 7.8, 1.6, 0, 0.8)
		add(10.6, 11.6, 1.8, 1.8, 0, 0.9)
		add(13.8, 13.2, 1.4, 1.4, 0, 0.7)
		add(20.3, 5.2, 1.4, 4.6, 0, 0.7)
		add(20.3, 5.2, 4.6, 1.4, 0, 0.7)
	else
		add(12.0, 12.0, 8.0, 8.0, 0, 2.0)
	end

	local setColor: any

	setColor = function(c: Color3)
		for index = 1, #parts do
			parts[index].BackgroundColor3 = c
		end
	end

	return { root = root, parts = parts, setColor = setColor }
end

local makeIcon: any

makeIcon = function(parent: Instance, x: number, y: number, size: number, text: string, accent: boolean, radius: number?): any
	local frame: any = new("Frame", {
		Name = "Icon",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size),
		ZIndex = 5,
	}, parent)
	rounded(frame, radius or 8)
	stroke(frame, accent and PAL.AccentHover or PAL.AccentDeep, 1)
	if accent then
		paintGradient(frame, PAL.AccentHover, PAL.AccentDeep, 90)
	else
		paintGradient(frame, Color3.fromRGB(58, 18, 26), PAL.BaseDeep, 90)
	end
	makeLabel({
		Parent = frame,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = text,
		TextColor3 = accent and PAL.Text or PAL.AccentSoft,
		TextSize = math.floor(size * 0.42),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 7,
	})
	return frame
end

local attachPress: any

attachPress = function(ctx: any, button: any): any
	local scale: any = new("UIScale", { Scale = 1 }, button)
	track(ctx, button.MouseButton1Down, function()
		TweenService:Create(scale, TWEEN_PRESS, { Scale = 0.955 }):Play()
	end)
	track(ctx, button.MouseButton1Up, function()
		TweenService:Create(scale, TWEEN_UP, { Scale = 1 }):Play()
	end)
	track(ctx, button.MouseLeave, function()
		TweenService:Create(scale, TWEEN_UP, { Scale = 1 }):Play()
	end)
	return scale
end
local makeSwitch: any
makeSwitch = function(ctx: any, parent: Instance, x: number, y: number, opts: any?): any
	opts = opts or {}
	local w: any = opts.w or 68
	local h: any = opts.h or 32
	local knobSize: any = opts.knob or (h - 6)
	local offX: any = opts.offX or 3
	local onX: any = opts.onX or (w - knobSize - 3)
	local zIndex: any = opts.zIndex or 5
	local on: any = opts.on == true
	local hover: any = false

	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		ZIndex = zIndex,
		Text = "",
	})
	rounded(button, h / 2)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1)
	local knob: any = new("Frame", {
		Name = "Knob",
		BackgroundColor3 = PAL.Text,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(offX, 3),
		Size = UDim2.fromOffset(knobSize, knobSize),
		ZIndex = zIndex + 2,
	}, button)
	rounded(knob, knobSize / 2)
	paintGradient(knob, PAL.White, Color3.fromRGB(206, 208, 216), 90)
	attachPress(ctx, button)

	local apply: any

	apply = function(animate: boolean)
		local bgColor: any = PAL.SurfaceHi
		local strokeColor: any = PAL.Stroke
		local knobColor: any = PAL.Muted
		if on then
			bgColor = hover and PAL.AccentHover or PAL.Accent
			strokeColor = hover and PAL.Text or PAL.AccentHover
			knobColor = PAL.Text
		else
			bgColor = hover and PAL.SurfaceTop or PAL.SurfaceHi
			strokeColor = hover and PAL.Muted or PAL.Stroke
			knobColor = PAL.Muted
		end
		local knobPos: any = UDim2.fromOffset(on and onX or offX, (h - knobSize) / 2)
		if animate then
			TweenService:Create(button, TWEEN_MED, { BackgroundColor3 = bgColor, BackgroundTransparency = 0 }):Play()
			TweenService:Create(buttonStroke, TWEEN_MED, { Color = strokeColor }):Play()
			TweenService:Create(knob, TWEEN_MED, { Position = knobPos, BackgroundColor3 = knobColor }):Play()
		else
			button.BackgroundColor3 = bgColor
			button.BackgroundTransparency = 0
			buttonStroke.Color = strokeColor
			knob.Position = knobPos
			knob.BackgroundColor3 = knobColor
		end
	end

	apply(false)

	track(ctx, button.MouseEnter, function()
		hover = true
		apply(true)
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		apply(true)
	end)
	track(ctx, button.Activated, function()
		on = not on
		apply(true)
		if opts.onChanged then
			opts.onChanged(on)
		end
	end)

	return {
		button = button,
		stroke = buttonStroke,
		knob = knob,
		get = function(): boolean
			return on
		end,
		set = function(value: any, animate: any)
			local nextValue: any = value == true
			if nextValue == on then
				return
			end
			on = nextValue
			apply(animate == true)
		end,
	}
end

local makeMiniToggle: any

makeMiniToggle = function(ctx: any, parent: Instance, x: number, y: number, width: number, text: string, subText: string?, getter: any, setter: any, opts: any?): any
	opts = opts or {}
	local compact: any = opts.compact == true
	local rootHeight: any = opts.height or (compact and 22 or 27)
	local root: any = new("Frame", {
		Name = opts.name or "MiniToggle",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, rootHeight),
		ZIndex = 5,
	}, parent)

	local swW: any = opts.switchW or (compact and 40 or 44)
	local swH: any = opts.switchH or (compact and 20 or 22)
	local knob: any = opts.knob or (compact and 14 or 16)
	local sw: any = makeSwitch(ctx, root, 0, compact and 1 or 0, {
		w = swW,
		h = swH,
		knob = knob,
		offX = 3,
		onX = swW - 3 - knob,
		on = getter() == true,
		zIndex = 6,
		onChanged = function(on: boolean)
			setter(on)
		end,
	})

	local labelX: any = swW + 8
	local labelTop: any = compact and 2 or 0
	local labelButton: any = makeButton({
		Parent = root,
		Position = UDim2.fromOffset(labelX, labelTop),
		Size = UDim2.fromOffset(math.max(10, width - labelX), compact and 14 or 13),
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Text,
		TextSize = opts.labelSize or 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	if subText and subText ~= "" then
		makeLabel({
			Parent = root,
			Position = UDim2.fromOffset(labelX, labelTop + 12),
			Size = UDim2.fromOffset(math.max(10, width - labelX), 12),
			Font = FONT_BODY,
			Text = subText,
			TextColor3 = PAL.Dim,
			TextSize = 8,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 6,
		})
	end

	local toggleFromLabel: any

	toggleFromLabel = function()
		local nextValue: any = not (getter() == true)
		setter(nextValue)
		sw.set(nextValue, true)
	end
	track(ctx, labelButton.Activated, toggleFromLabel)
	track(ctx, labelButton.MouseEnter, function()
		labelButton.TextColor3 = PAL.AccentSoft
	end)
	track(ctx, labelButton.MouseLeave, function()
		labelButton.TextColor3 = PAL.Text
	end)

	local refresh: any

	refresh = function()
		sw.set(getter() == true, false)
	end
	addRefresher(ctx, refresh)

	return { root = root, switch = sw, refresh = refresh }
end

local makeSlider: any

makeSlider = function(ctx: any, parent: Instance, x: number, y: number, w: number, opts: any?): any
	opts = opts or {}
	local minValue: any = tonumber(opts.min) or 0
	local maxValue: any = tonumber(opts.max) or 1
	if maxValue <= minValue then
		maxValue = minValue + 1
	end
	local step: any = tonumber(opts.step) or ((maxValue - minValue) / 100)
	if step <= 0 then
		step = (maxValue - minValue) / 100
	end
	local labelH: any = opts.labelH or 12
	local height: any = opts.height or 28
	local stageH: any = opts.stageH or (height - labelH)
	local labelSize: any = opts.labelSize or 8
	local valueSize: any = opts.valueSize or 12
	local knobSize: any = opts.knob or 12
	local valueW: any = opts.valueW or 82

	local root: any = new("Frame", {
		Name = opts.name or "Slider",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, height),
		ZIndex = 5,
	}, parent)

	makeLabel({
		Parent = root,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(math.max(20, w - valueW - 4), labelH + 2),
		Font = FONT_BOLD,
		Text = string.upper(tostring(opts.label or "")),
		TextColor3 = PAL.Dim,
		TextSize = labelSize,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	local valueLabel: any = makeLabel({
		Parent = root,
		Position = UDim2.fromOffset(w - valueW, -1),
		Size = UDim2.fromOffset(valueW, labelH + 2),
		Font = FONT_HEAD,
		Text = "",
		TextColor3 = PAL.AccentSoft,
		TextSize = valueSize,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})

	local stage: any = new("Frame", {
		Name = "Stage",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, labelH),
		Size = UDim2.fromOffset(w, stageH),
		ZIndex = 6,
	}, root)
	local trackY: any = math.floor((stageH - 4) / 2)
	local trackBar: any = new("Frame", {
		Name = "Track",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.fromOffset(w, 4),
		ZIndex = 6,
	}, stage)
	rounded(trackBar, 2)
	local fill: any = new("Frame", {
		Name = "Fill",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.fromOffset(0, 4),
		ZIndex = 7,
	}, stage)
	rounded(fill, 2)
	paintGradient(fill, PAL.AccentHover, PAL.AccentDeep, 0)
	local knob: any = new("Frame", {
		Name = "Knob",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.fromOffset(knobSize, knobSize),
		ZIndex = 8,
	}, stage)
	rounded(knob, knobSize / 2)
	paintGradient(knob, PAL.White, Color3.fromRGB(206, 208, 216), 90)

	local hit: any = makeButton({
		Parent = stage,
		Position = UDim2.fromOffset(0, -2),
		Size = UDim2.fromOffset(w, stageH + 4),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
	})

	local clampValue: any

	clampValue = function(v: number): number
		return math.clamp(v, minValue, maxValue)
	end
	local snap: any
	snap = function(v: number): number
		local snapped: any = math.floor((clampValue(v) - minValue) / step + 0.5) * step + minValue
		return clampValue(snapped)
	end
	local formatValue: any
	formatValue = function(v: number): string
		if opts.format then
			return tostring(opts.format(v))
		end
		return tostring(v)
	end

	local value: any = snap(tonumber(opts.value) or minValue)
	local paint: any
	paint = function()
		local fraction: any = (value - minValue) / (maxValue - minValue)
		fill.Size = UDim2.new(fraction, 0, 0, 4)
		knob.Position = UDim2.new(fraction, 0, 0.5, 0)
		valueLabel.Text = formatValue(value)
	end
	paint()

	local dragging: any = false
	local setFromPointer: any
	setFromPointer = function(pointerX: number)
		local absX: any = hit.AbsolutePosition.X
		local absW: any = hit.AbsoluteSize.X
		if absW <= 0 then
			return
		end
		local fraction: any = math.clamp((pointerX - absX) / absW, 0, 1)
		local nextValue: any = snap(minValue + fraction * (maxValue - minValue))
		if math.abs(nextValue - value) < step * 0.25 then
			return
		end
		value = nextValue
		paint()
		if opts.onChanged then
			opts.onChanged(value)
		end
	end

	track(ctx, hit.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromPointer(inputObject.Position.X)
		end
	end)
	track(ctx, hit.InputEnded, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	track(ctx, UserInputService.InputChanged, function(inputObject: any)
		if dragging and (inputObject.UserInputType == Enum.UserInputType.MouseMovement or inputObject.UserInputType == Enum.UserInputType.Touch) then
			setFromPointer(inputObject.Position.X)
		end
	end)
	track(ctx, UserInputService.InputEnded, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	track(ctx, hit.MouseEnter, function()
		knob.BackgroundColor3 = PAL.White
	end)

	local setValue: any

	setValue = function(nextValue: any)
		local snapped: any = snap(tonumber(nextValue) or minValue)
		if math.abs(snapped - value) < step * 0.25 then
			return
		end
		value = snapped
		paint()
	end
	addRefresher(ctx, function()
		if opts.get then
			setValue(opts.get())
		end
	end)

	return {
		root = root,
		set = setValue,
		get = function(): number
			return value
		end,
	}
end

local makeChoiceChip: any

makeChoiceChip = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, getActive: any, onClick: any, fontSize: number?): any
	local hover: any = false
	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Muted,
		TextSize = fontSize or 9,
		ZIndex = 5,
	})
	rounded(button, 5)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1)
	attachPress(ctx, button)

	local paint: any

	paint = function()
		local active: any = getActive() == true
		if active then
			button.BackgroundColor3 = PAL.AccentTint
			buttonStroke.Color = PAL.AccentDeep
			button.TextColor3 = PAL.AccentSoft
		elseif hover then
			button.BackgroundColor3 = PAL.RaisedHover
			buttonStroke.Color = PAL.AccentSoft
			button.TextColor3 = PAL.Text
		else
			button.BackgroundColor3 = PAL.Raised
			buttonStroke.Color = PAL.Stroke
			button.TextColor3 = PAL.Muted
		end
	end
	paint()
	track(ctx, button.MouseEnter, function()
		hover = true
		paint()
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		paint()
	end)
	track(ctx, button.Activated, function()
		if onClick then
			onClick()
		end
		paint()
	end)
	addRefresher(ctx, paint)
	return { button = button, refresh = paint }
end

local makeActionButton: any

makeActionButton = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, styleName: string, onClick: any, opts: any?): any
	opts = opts or {}
	local styles: {[string]: any} = {
		default = { bg = PAL.Raised, border = PAL.Stroke, text = PAL.Text, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
		accent = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		primary = { bg = PAL.Accent, border = PAL.AccentHover, text = PAL.Text, hoverBg = PAL.AccentHover, hoverBorder = PAL.Text, hoverText = PAL.Text },
		danger = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		ghost = { bg = PAL.SurfaceHi, border = PAL.Stroke, text = PAL.Muted, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
	}
	local style: any = styles[styleName] or styles.default
	local hover: any = false
	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = style.bg,
		BackgroundTransparency = 0,
		Font = opts.font or FONT_BOLD,
		Text = "",
		TextColor3 = style.text,
		TextSize = opts.fontSize or 10,
		ZIndex = 5,
	})
	rounded(button, opts.radius or 6)
	local buttonStroke: any = stroke(button, style.border, 1)
	local label: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = opts.font or FONT_BOLD,
		Text = text,
		TextColor3 = style.text,
		TextSize = opts.fontSize or 10,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	})
	attachPress(ctx, button)

	local paint: any

	paint = function(animate: boolean)
		local bg: any = hover and style.hoverBg or style.bg
		local border: any = hover and style.hoverBorder or style.border
		local txt: any = hover and style.hoverText or style.text
		if animate then
			TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = bg }):Play()
			TweenService:Create(buttonStroke, TWEEN_FAST, { Color = border }):Play()
			label.TextColor3 = txt
		else
			button.BackgroundColor3 = bg
			buttonStroke.Color = border
			label.TextColor3 = txt
		end
	end
	paint(false)
	track(ctx, button.MouseEnter, function()
		hover = true
		paint(true)
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		paint(true)
	end)
	track(ctx, button.Activated, function()
		if onClick then
			onClick()
		end
	end)
	return {
		button = button,
		label = label,
		setText = function(newText: string)
			label.Text = newText
		end,
	}
end

local makeKeybindButton: any

makeKeybindButton = function(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any): any
	opts = opts or {}
	local fontSize: any = opts.fontSize or 16
	local hover: any = false
	local button: any = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		ZIndex = 5,
		Text = "",
	})
	rounded(button, 6)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1)
	new("Frame", {
		Name = "Gloss",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.82,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 0, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 6,
	}, button)
	new("Frame", {
		Name = "Lip",
		Active = false,
		AnchorPoint = Vector2.new(0, 1),
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 1, -4),
		Size = UDim2.new(1, -2, 0, 3),
		ZIndex = 6,
	}, button)
	local label: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = "...",
		TextColor3 = PAL.Text,
		TextSize = fontSize,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 7,
	})
	attachPress(ctx, button)

	local refresh: any

	refresh = function()
		local state: any = "idle"
		if opts.getState then
			state = opts.getState()
		end
		local capturing: any = state == "capturing"
		local active: any = state == "active" or state == "on"
		local text: any = opts.getText and opts.getText() or "--"
		if capturing then
			button.BackgroundColor3 = PAL.SurfaceHi
			buttonStroke.Color = PAL.Accent
			label.TextColor3 = PAL.AccentSoft
			label.Text = "..."
		elseif active then
			button.BackgroundColor3 = PAL.AccentTint
			buttonStroke.Color = PAL.AccentDeep
			label.TextColor3 = PAL.AccentSoft
			label.Text = text
		elseif hover then
			button.BackgroundColor3 = PAL.RaisedHover
			buttonStroke.Color = PAL.AccentSoft
			label.TextColor3 = PAL.Text
			label.Text = text
		else
			button.BackgroundColor3 = PAL.Raised
			buttonStroke.Color = PAL.Stroke
			label.TextColor3 = PAL.Text
			label.Text = text
		end
	end
	refresh()
	track(ctx, button.MouseEnter, function()
		hover = true
		refresh()
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		refresh()
	end)
	track(ctx, button.Activated, function()
		if opts.onClick then
			opts.onClick()
		end
		refresh()
	end)
	addRefresher(ctx, refresh)
	return { button = button, label = label, refresh = refresh }
end

local notify: any

notify = function(ctx: any, message: string, color: Color3?)
	if not ctx.toastLabel or ctx.destroyed then
		return
	end
	ctx.toastLabel.Text = message
	ctx.toastLabel.TextColor3 = color or PAL.AccentSoft
	ctx.toastLabel.Visible = true
	ctx.toastExpires = os.clock() + 2.4
end

local finishCapture: any

finishCapture = function(ctx: any)
	if ctx.captureTarget ~= nil then
		ctx.captureTarget = nil
		ctx.captureLockUntil = os.clock() + 0.35
	end
end

local cancelCapture: any

cancelCapture = function(ctx: any)
	finishCapture(ctx)
end

local toggleCapture: any

toggleCapture = function(ctx: any, target: string)
	if ctx.captureTarget == target then
		finishCapture(ctx)
		notify(ctx, "Key capture cancelled.", PAL.Muted)
	else
		ctx.captureTarget = target
		notify(ctx, "Press a key for " .. targetName(target) .. ". Escape cancels.", PAL.AccentSoft)
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local validateCapture: any

validateCapture = function(ctx: any, target: string, key: any): (boolean, string?)
	if key == nil or key == Enum.KeyCode.Unknown or RESERVED_KEYS[key] then
		return false, "That key is reserved."
	end
	for otherTarget, bound in pairs(ctx.config.Keys) do
		if otherTarget ~= target and type(bound) == "string" and bound == key.Name then
			return false, "Already bound to " .. targetName(otherTarget) .. "."
		end
	end
	return true, nil
end

local handleCaptureInput: any

handleCaptureInput = function(ctx: any, inputObject: any): boolean
	local target: any = ctx.captureTarget
	if target == nil then
		return false
	end
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return true
	end
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local key: any = inputObject.KeyCode
	if key == nil then
		return true
	end
	finishCapture(ctx)
	if key == Enum.KeyCode.Escape then
		notify(ctx, "Key capture cancelled.", PAL.Muted)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
		return true
	end
	local ok, message = validateCapture(ctx, target, key)
	if not ok then
		notify(ctx, message or "That key is not allowed.", PAL.Ember)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
		return true
	end
	ctx.config.Keys[target] = key.Name
	notify(ctx, targetName(target) .. " bound to " .. keyLabel(key.Name) .. ".", PAL.Success)
	if ctx.refreshAll then
		ctx.refreshAll()
	end
	return true
end

local pageHeader: any

pageHeader = function(ctx: any, page: Instance, index: string, title: string, subtitle: string, iconId: string?)
	local badge: any = new("Frame", {
		Name = "HeaderBadge",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 14),
		Size = UDim2.fromOffset(38, 38),
		ZIndex = 4,
	}, page)
	rounded(badge, 9)
	stroke(badge, PAL.AccentDeep, 1, 0.15)
	paintGradient(badge, Color3.fromRGB(74, 22, 32), PAL.BaseDeep, 90)
	local badgeGlow: any = new("Frame", {
		Name = "BadgeGlow",
		Active = false,
		BackgroundColor3 = PAL.Accent,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(19, 19),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 5,
	}, badge)
	rounded(badgeGlow, 17)
	local icon: any = makeVectorIcon(badge, 24, iconId or "home", 6, PAL.AccentSoft)
	icon.root.Position = UDim2.fromOffset(7, 7)
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(70, 8),
		Size = UDim2.fromOffset(400, 12),
		Font = FONT_BOLD,
		Text = index .. "  " .. subtitle,
		TextColor3 = PAL.AccentSoft,
		TextSize = 9,
		ZIndex = 5,
	})
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(70, 17),
		Size = UDim2.fromOffset(380, 42),
		Font = FONT_HEAD,
		Text = title,
		TextColor3 = PAL.Text,
		TextSize = 32,
		ZIndex = 5,
	})
	local rule: any = new("Frame", {
		Name = "Rule",
		Active = false,
		BackgroundColor3 = PAL.Edge,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 68),
		Size = UDim2.fromOffset(644, 1),
		ZIndex = 4,
	}, page)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)
end

local makePage: any

makePage = function(ctx: any, id: string): any
	local page: any = new("Frame", {
		Name = "Page_" .. id,
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(688, 548),
		Visible = false,
		ZIndex = 3,
	}, ctx.content)
	ctx.pages[id] = page
	return page
end
local readBrainStats: any
readBrainStats = function(ctx: any): any
	if ctx.api and ctx.api.brain and type(ctx.api.brain.getStats) == "function" then
		local ok, res = pcall(ctx.api.brain.getStats)
		if ok and type(res) == "table" then
			return res
		end
	end
	return {}
end

local makeStatRow: any

makeStatRow = function(parent: Instance, y: number, text: string, valueX: number, valueW: number, valueSize: number?, captionX: number?, captionW: number?): any
	makeLabel({
		Parent = parent,
		Position = UDim2.fromOffset(captionX or 16, y + 4),
		Size = UDim2.fromOffset(captionW or 130, 12),
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 6,
	})
	return makeLabel({
		Parent = parent,
		Position = UDim2.fromOffset(valueX, y),
		Size = UDim2.fromOffset(valueW, 18),
		Font = FONT_HEAD,
		Text = "--",
		TextColor3 = PAL.Text,
		TextSize = valueSize or 13,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
	})
end

local executorGlobal: any

executorGlobal = function(name: string): any
	local globalTable: any = _G
	local direct: any = globalTable[name]
	if direct ~= nil then
		return direct
	end
	local sharedTable: any = shared
	local sharedValue: any = sharedTable[name]
	if sharedValue ~= nil then
		return sharedValue
	end
	local getgenvRaw: any = rawget(_G, "getgenv")
	if type(getgenvRaw) == "function" then
		local ok, env = pcall(getgenvRaw)
		if ok and type(env) == "table" then
			local envTable: any = env
			if envTable[name] ~= nil then
				return envTable[name]
			end
		end
	end
	return nil
end

local encodeQueryValue: any

encodeQueryValue = function(text: any): string
	local ok, encoded = pcall(function()
		return HttpService:UrlEncode(tostring(text))
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return tostring(text)
end

local httpGetText: any

httpGetText = function(url: string): string?
	local requestFn: any = executorGlobal("request")
	if type(requestFn) == "function" then
		local ok, response = pcall(requestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body: any = data.Body or data.body
			if type(body) == "string" and #body > 0 then
				return body
			end
		end
	end
	local httpRequestFn: any = executorGlobal("http_request")
	if type(httpRequestFn) == "function" then
		local ok, response = pcall(httpRequestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body: any = data.Body or data.body
			if type(body) == "string" and #body > 0 then
				return body
			end
		end
	end
	local okGame, bodyGame = pcall(function()
		local gameAny: any = game
		return gameAny:HttpGet(url)
	end)
	if okGame and type(bodyGame) == "string" and #bodyGame > 0 then
		return bodyGame
	end
	return nil
end

local decodeJsonText: any

decodeJsonText = function(text: string?): any
	if type(text) ~= "string" or #text == 0 then
		return nil
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(text)
	end)
	if ok then
		return decoded
	end
	return nil
end

local serverListFromText: any

serverListFromText = function(decoded: any): any
	if type(decoded) ~= "table" then
		return nil
	end
	local data: any = decoded
	if type(data.servers) == "table" then
		return data.servers
	end
	if type(data.data) == "table" then
		local inner: any = data.data
		if type(inner.servers) == "table" then
			return inner.servers
		end
		if #inner > 0 then
			return inner
		end
	end
	if #data > 0 then
		return data
	end
	return nil
end

local regionFromServerEntry: any

regionFromServerEntry = function(entry: any): (string?, string?)
	if type(entry) ~= "table" then
		return nil, nil
	end
	local data: any = entry
	local city: any = data.city
	local countryCode: any = data.region_code or data.country_code
	if (type(city) ~= "string" or #city == 0) and type(data.server) == "table" then
		local inner: any = data.server
		if type(city) ~= "string" or #city == 0 then
			city = inner.city
		end
		countryCode = countryCode or inner.region_code or inner.country_code
	end
	if type(city) == "string" and #city > 0 then
		if type(countryCode) == "string" and #countryCode == 2 then
			return city, string.upper(countryCode)
		end
		return city, nil
	end
	return nil, nil
end

local jobIdFromEntry: any

jobIdFromEntry = function(entry: any): string?
	if type(entry) == "string" then
		if #entry > 8 then
			return entry
		end
		return nil
	end
	if type(entry) ~= "table" then
		return nil
	end
	local data: any = entry
	for _, key in ipairs({"id", "job_id", "jobId", "server_id", "serverId", "guid"}) do
		local value: any = data[key]
		if type(value) == "string" and #value > 8 then
			return value
		end
	end
	if type(data.server) == "table" then
		return jobIdFromEntry(data.server)
	end
	return nil
end

local findHopCandidate: any

findHopCandidate = function(): (string?, string?)
	local placeId: any = tostring(game.PlaceId)
	local currentJob: any = game.JobId
	if type(currentJob) ~= "string" or #currentJob == 0 then
		return nil, "No live server"
	end
	local detailsUrl: any = "https://apis.rovalra.com/v1/servers/details?place_id=" .. placeId .. "&server_ids=" .. encodeQueryValue(currentJob)
	local details: any = decodeJsonText(httpGetText(detailsUrl))
	local detailsList: any = serverListFromText(details)
	local city: string? = nil
	local countryCode: string? = nil
	if type(detailsList) == "table" then
		local list: any = detailsList
		for _, entry in ipairs(list) do
			local foundCity, foundCountryCode = regionFromServerEntry(entry)
			if foundCity ~= nil then
				city = foundCity
				countryCode = foundCountryCode
				break
			end
		end
	end
	local candidates: {string} = {}
	local seen: {[string]: boolean} = {[currentJob] = true}
	if city ~= nil and #city > 0 then
		local regionUrl: any = "https://apis.rovalra.com/v1/servers/region?place_id=" .. placeId .. "&limit=100&city=" .. encodeQueryValue(city)
		if countryCode ~= nil and #countryCode == 2 then
			regionUrl = regionUrl .. "&country=" .. encodeQueryValue(countryCode)
		end
		regionUrl = regionUrl .. "&cursor=0"
		local regionList: any = serverListFromText(decodeJsonText(httpGetText(regionUrl)))
		if type(regionList) == "table" then
			local list: any = regionList
			for _, entry in ipairs(list) do
				local id: any = jobIdFromEntry(entry)
				if id ~= nil and not seen[id] then
					seen[id] = true
					table.insert(candidates, id)
				end
			end
		end
	end
	if #candidates > 0 then
		return candidates[math.random(1, #candidates)], city
	end
	local publicUrl: any = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?limit=100&sortOrder=Asc&excludeFullGames=true"
	local publicList: any = serverListFromText(decodeJsonText(httpGetText(publicUrl)))
	if type(publicList) == "table" then
		local list: any = publicList
		for _, entry in ipairs(list) do
			local id: any = jobIdFromEntry(entry)
			if id ~= nil and not seen[id] then
				seen[id] = true
				table.insert(candidates, id)
			end
		end
	end
	if #candidates == 0 then
		return nil, "No servers found"
	end
	return candidates[math.random(1, #candidates)], city and ("region " .. city) or "public"
end

local rejoinCurrentServer: any

rejoinCurrentServer = function(): (boolean, string)
	local jobId: any = game.JobId
	if type(jobId) ~= "string" or #jobId == 0 then
		return false, "No live server"
	end
	local ok: any = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then
		return false, "Rejoin failed"
	end
	return true, "Rejoining current server"
end

local hopToFreshServer: any

hopToFreshServer = function(): (boolean, string)
	local okFind, candidate, info = pcall(findHopCandidate)
	if not okFind then
		return false, "Region lookup failed"
	end
	if type(candidate) ~= "string" or #candidate == 0 then
		return false, tostring(info or "No servers found")
	end
	local regionText: any = type(info) == "string" and info or "public"
	local okTeleport: any = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, candidate, LocalPlayer)
	end)
	if not okTeleport then
		return false, "Hop failed"
	end
	return true, "Hopping to " .. regionText
end

local buildHome: any

buildHome = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "01", "HOME", "OVERVIEW", "home")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(478, 13),
		Size = UDim2.fromOffset(186, 11),
		Font = FONT_BOLD,
		Text = "IN SERVER",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local playerCountLabel: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(478, 25),
		Size = UDim2.fromOffset(186, 30),
		Font = FONT_HEAD,
		RichText = true,
		Text = "0 / 15",
		TextColor3 = PAL.Text,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local banner: any = makePanel(ctx, page, 24, 82, 640, 150, { tinted = true, radius = 9 })
	addRail(banner, 150)

	local eyebrow: any = new("Frame", {
		Name = "Eyebrow",
		Active = false,
		BackgroundColor3 = PAL.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 14),
		Size = UDim2.fromOffset(128, 18),
		ZIndex = 4,
	}, banner)
	rounded(eyebrow, 4)
	stroke(eyebrow, PAL.AccentDeep, 1)
	makeLabel({
		Parent = eyebrow,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_BOLD,
		Text = "AUTO FIGHT",
		TextColor3 = PAL.AccentSoft,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 5,
	})
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(158, 17),
		Size = UDim2.fromOffset(120, 11),
		Font = FONT_BOLD,
		Text = "TSB NATIVE",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 4,
	})
	addDivider(banner, 436, 14, 1).Size = UDim2.fromOffset(1, 120)

	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(452, 16),
		Size = UDim2.fromOffset(168, 11),
		Font = FONT_BOLD,
		Text = "PROFILE",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
	})
	local metricDefs: any = {
		{ label = "REACTION", get = function(): string
			return string.format("%.2fs", tonumber(config.AutoBlock.ReactionMax) or 0)
		end },
		{ label = "SLOW EXTRA", get = function(): string
			return string.format("%.2fs", tonumber(config.AutoBlock.SlowExtraMax) or 0)
		end },
		{ label = "M1 DELAY", get = function(): string
			return string.format("%.2fs", tonumber(config.AutoBlock.CounterDelayMax) or 0)
		end },
	}
	local metricValues: any = {}
	for metricIndex, metric in ipairs(metricDefs) do
		local metricY: any = 34 + (metricIndex - 1) * 28
		makeLabel({
			Parent = banner,
			Position = UDim2.fromOffset(452, metricY + 3),
			Size = UDim2.fromOffset(90, 12),
			Font = FONT_BOLD,
			Text = metric.label,
			TextColor3 = PAL.Dim,
			TextSize = 8,
			ZIndex = 4,
		})
		metricValues[metricIndex] = makeLabel({
			Parent = banner,
			Position = UDim2.fromOffset(542, metricY - 1),
			Size = UDim2.fromOffset(78, 18),
			Font = FONT_HEAD,
			Text = metric.get(),
			TextColor3 = PAL.AccentSoft,
			TextSize = 15,
			TextXAlignment = Enum.TextXAlignment.Right,
			ZIndex = 4,
		})
		if metricIndex < 3 then
			addDivider(banner, 452, metricY + 21, 168)
		end
	end
	addDivider(banner, 452, 111, 168)
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(452, 121),
		Size = UDim2.fromOffset(90, 12),
		Font = FONT_BOLD,
		Text = "PING",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 4,
	})
	local profilePingLabel: any = makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(542, 117),
		Size = UDim2.fromOffset(78, 18),
		Font = FONT_HEAD,
		Text = "-- ms",
		TextColor3 = PAL.Dim,
		TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 4,
	})

	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(24, 40),
		Size = UDim2.fromOffset(420, 54),
		Font = FONT_HEAD,
		Text = "FIGHTS",
		TextColor3 = PAL.Accent,
		TextSize = 46,
		TextTransparency = 0.58,
		ZIndex = 3,
	})
	local heroTitle: any = makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(20, 36),
		Size = UDim2.fromOffset(420, 54),
		Font = FONT_HEAD,
		Text = "FIGHTS",
		TextColor3 = PAL.Text,
		TextSize = 46,
		ZIndex = 4,
	})
	new("UIGradient", {
		Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(255, 170, 179)),
		Rotation = 90,
	}, heroTitle)
	local flashRule: any = new("Frame", {
		Name = "FlashRule",
		Active = false,
		BackgroundColor3 = PAL.Accent,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(22, 96),
		Size = UDim2.fromOffset(26, 2),
		ZIndex = 4,
	}, banner)
	rounded(flashRule, 1)
	paintGradient(flashRule, PAL.AccentHover, PAL.AccentDeep, 0)
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(56, 90),
		Size = UDim2.fromOffset(280, 11),
		Font = FONT_BOLD,
		Text = "THE STRONGEST BATTLEGROUNDS",
		TextColor3 = PAL.Muted,
		TextSize = 8,
		ZIndex = 4,
	})
	makeLabel({
		Parent = banner,
		Position = UDim2.fromOffset(22, 108),
		Size = UDim2.fromOffset(340, 13),
		Font = FONT_BODY,
		Text = "Humanized auto block with a self-learning fight brain",
		TextColor3 = PAL.Muted,
		TextSize = 10,
		ZIndex = 4,
	})
	local stateChip: any = new("Frame", {
		Name = "StateChip",
		Active = false,
		BackgroundColor3 = PAL.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 124),
		Size = UDim2.fromOffset(216, 20),
		ZIndex = 4,
	}, banner)
	rounded(stateChip, 5)
	local stateChipStroke: any = stroke(stateChip, PAL.StrokeSoft, 1)
	local stateDot: any = new("Frame", {
		Name = "Dot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(9, 7),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 5,
	}, stateChip)
	rounded(stateDot, 3)
	local stateLabel: any = makeLabel({
		Parent = stateChip,
		Position = UDim2.fromOffset(22, 4),
		Size = UDim2.fromOffset(188, 12),
		Font = FONT_BOLD,
		Text = "AUTO FIGHT : OFF",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 5,
	})

	local serverCard: any = makePanel(ctx, page, 24, 248, 392, 126, { radius = 8 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(16, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(39, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "SERVER CONTROL", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(286, 15), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "SHORTCUTS", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(serverCard, 16, 38, 360)

	local makeCommandRow: any

	makeCommandRow = function(x: number, y: number, w: number, title: string, sub: string, onClick: any): any
		local button: any = makeButton({
			Parent = serverCard,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 34),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 5,
		})
		rounded(button, 6)
		local buttonStroke: any = stroke(button, PAL.StrokeSoft, 1)
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(260, 13), Font = FONT_BOLD, Text = title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 6 })
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(260, 12), Font = FONT_BODY, Text = sub, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 6 })
		local arrow: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(w - 28, 7), Size = UDim2.fromOffset(16, 18), Font = FONT_HEAD, Text = ">", TextColor3 = PAL.Dim, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		attachPress(ctx, button)
		track(ctx, button.MouseEnter, function()
			TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = PAL.RaisedHover }):Play()
			TweenService:Create(buttonStroke, TWEEN_FAST, { Color = PAL.Stroke }):Play()
			TweenService:Create(arrow, TWEEN_FAST, { TextColor3 = PAL.AccentSoft, Position = UDim2.fromOffset(w - 25, 7) }):Play()
		end)
		track(ctx, button.MouseLeave, function()
			TweenService:Create(button, TWEEN_FAST, { BackgroundColor3 = PAL.Raised }):Play()
			TweenService:Create(buttonStroke, TWEEN_FAST, { Color = PAL.StrokeSoft }):Play()
			TweenService:Create(arrow, TWEEN_FAST, { TextColor3 = PAL.Dim, Position = UDim2.fromOffset(w - 28, 7) }):Play()
		end)
		track(ctx, button.Activated, function()
			if onClick then
				onClick()
			end
		end)
		return button
	end

	local rejoinButton: any = makeCommandRow(16, 46, 360, "REJOIN SERVER", "Reset session state", function()
		local ok, message = rejoinCurrentServer()
		if ok then
			notify(ctx, message, PAL.AccentSoft)
		else
			notify(ctx, message, PAL.Ember)
		end
	end)
	local hopButton: any = makeCommandRow(16, 84, 360, "SERVER HOP", "Move to a fresh server", function()
		notify(ctx, "Finding a fresh server...", PAL.AccentSoft)
		task.spawn(function()
			local ok, message = hopToFreshServer()
			if ok then
				notify(ctx, message, PAL.Success)
			else
				notify(ctx, message, PAL.Ember)
			end
		end)
	end)
	rejoinButton.Name = "RejoinButton"
	hopButton.Name = "HopButton"

	local liveCard: any = makePanel(ctx, page, 432, 248, 232, 126, { radius = 8 })
	local liveRing: any = new("Frame", {
		Name = "LiveRing",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(13, 50),
		Size = UDim2.fromOffset(13, 13),
		ZIndex = 5,
	}, liveCard)
	rounded(liveRing, 7)
	local liveRingStroke: any = stroke(liveRing, PAL.AccentDeep, 1, 0.45)
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(38, 10), Size = UDim2.fromOffset(170, 20), Font = FONT_HEAD, Text = "LIVE STATUS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(liveCard, 14, 38, 204)
	local liveDot: any = new("Frame", {
		Name = "LiveDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 53),
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 5,
	}, liveCard)
	rounded(liveDot, 4)
	local liveStatusLabel: any = makeLabel({
		Parent = liveCard,
		Position = UDim2.fromOffset(30, 44),
		Size = UDim2.fromOffset(188, 24),
		Font = FONT_HEAD,
		Text = "Ready",
		TextColor3 = PAL.Text,
		TextSize = 19,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	})
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(16, 78), Size = UDim2.fromOffset(120, 11), Font = FONT_BOLD, Text = "CHAIN", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local liveEcho: any = makeLabel({
		Parent = liveCard,
		Position = UDim2.fromOffset(16, 92),
		Size = UDim2.fromOffset(200, 12),
		Font = FONT_BOLD,
		Text = "chain idle",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
	})
	ctx.homeLiveRing = liveRing

	local creditsCard: any = makePanel(ctx, page, 24, 386, 640, 146, { radius = 8 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(38, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "CREDITS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 12), Font = FONT_BOLD, Text = "CONTRIBUTORS", TextColor3 = PAL.Dim, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(creditsCard, 16, 36, 608)

	local credits: any = {
		{ role = "OWNER", name = "@amysteryman765", sub = "Creator", initial = "A", tint = Color3.fromRGB(255, 70, 86) },
		{ role = "HELPER", name = "DeepSeek V4.1", sub = "Script helper", initial = "D", tint = Color3.fromRGB(108, 132, 244) },
		{ role = "TESTER", name = "@drunkborne", sub = "Testing", initial = "T", tint = Color3.fromRGB(224, 158, 82) },
		{ role = "MIT", name = "Ayer @aristooey", sub = "Auto Block: Original work by Ayer (@aristooey)", initial = "M", tint = Color3.fromRGB(70, 184, 154) },
	}
	for creditIndex, info in ipairs(credits) do
		local column: any = (creditIndex - 1) % 2
		local row: any = math.floor((creditIndex - 1) / 2)
		local x: any = 16 + column * 308
		local y: any = 44 + row * 46
		local avatar: any = new("Frame", {
			Name = "Avatar",
			Active = false,
			BackgroundColor3 = PAL.SurfaceHi,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(38, 38),
			ZIndex = 5,
		}, creditsCard)
		rounded(avatar, 19)
		stroke(avatar, info.tint, 1.5)
		makeLabel({
			Parent = avatar,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromScale(1, 1),
			Font = FONT_HEAD,
			Text = info.initial,
			TextColor3 = PAL.Text,
			TextSize = 17,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 6,
		})
		makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(x + 46, y - 3), Size = UDim2.fromOffset(200, 11), Font = FONT_BOLD, Text = info.role, TextColor3 = PAL.AccentSoft, TextSize = 9, ZIndex = 5 })
		makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(x + 46, y + 9), Size = UDim2.fromOffset(240, 17), Font = FONT_BOLD, Text = info.name, TextColor3 = PAL.Text, TextSize = 13, ZIndex = 5 })
		makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(x + 46, y + 27), Size = UDim2.fromOffset(236, 12), Font = FONT_BODY, Text = info.sub, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 5 })
	end

	addRefresher(ctx, function()
		local fightOn: any = config.Fights.Enabled == true
		local blockOn: any = config.AutoBlock.Enabled == true
		local trainingOn: any = config.Brain.Training == true
		local brain: any = readBrainStats(ctx)

		local playerCount: any = 0
		local okPlayers, list = pcall(function()
			return Players:GetPlayers()
		end)
		if okPlayers and type(list) == "table" then
			playerCount = #list
		end
		local maxPlayers: any = Players.MaxPlayers
		if not maxPlayers or maxPlayers <= 0 then
			maxPlayers = 15
		end
		playerCountLabel.Text = string.format("<font color=\"rgb(242,239,235)\">%d</font><font color=\"rgb(118,122,138)\"> / %d</font>", playerCount, maxPlayers)

		for metricIndex, metric in ipairs(metricDefs) do
			metricValues[metricIndex].Text = metric.get()
		end
		local ms: any = pingMilliseconds()
		profilePingLabel.Text = pingText(ms)
		profilePingLabel.TextColor3 = pingColor(ms)

		stateLabel.Text = fightOn and "AUTO FIGHT : ON" or "AUTO FIGHT : OFF"
		stateLabel.TextColor3 = fightOn and PAL.Text or PAL.Muted
		stateDot.BackgroundColor3 = fightOn and PAL.Accent or PAL.Dim
		stateChipStroke.Color = fightOn and Color3.fromRGB(120, 34, 46) or PAL.StrokeSoft

		local targetMode: any = config.Fights.TargetMode == "Target" and "Target" or "Auto"
		local statusText: any = "Ready"
		local statusColor: any = PAL.Text
		if fightOn then
			if trainingOn then
				statusText = "Training"
				statusColor = PAL.Success
			elseif targetMode == "Target" then
				statusText = "Locked On"
				statusColor = PAL.AccentSoft
			else
				statusText = "Fighting"
				statusColor = PAL.AccentSoft
			end
		elseif blockOn then
			statusText = "Block Only"
			statusColor = PAL.Ember
		end
		liveStatusLabel.Text = statusText
		liveStatusLabel.TextColor3 = statusColor
		liveDot.BackgroundColor3 = statusColor
		liveRingStroke.Color = fightOn and PAL.AccentDeep or PAL.StrokeSoft
		liveRingStroke.Transparency = fightOn and 0.25 or 0.85

		local targetNameText: any = tostring(brain.target or "none")
		local planText: any = tostring(brain.activePlan or "none")
		if fightOn then
			if targetNameText ~= "none" and targetNameText ~= "" then
				if planText ~= "none" and planText ~= "" then
					liveEcho.Text = targetNameText .. "  -  " .. planText
				else
					liveEcho.Text = targetNameText
				end
			elseif targetMode == "Target" and tostring(config.Fights.TargetLabel or "") ~= "" then
				liveEcho.Text = "Waiting for " .. tostring(config.Fights.TargetLabel)
			else
				liveEcho.Text = "Scanning for targets"
			end
			liveEcho.TextColor3 = PAL.Muted
		elseif blockOn then
			liveEcho.Text = "Block reactions armed"
			liveEcho.TextColor3 = PAL.Ember
		else
			liveEcho.Text = "chain idle"
			liveEcho.TextColor3 = PAL.Muted
		end
	end)
end

local buildMain: any

buildMain = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "02", "MAIN", "AUTO FIGHT", "main")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 11),
		Size = UDim2.fromOffset(170, 12),
		Font = FONT_BOLD,
		Text = "MASTER STATUS",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local headerState: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 25),
		Size = UDim2.fromOffset(170, 24),
		Font = FONT_HEAD,
		Text = "OFFLINE",
		TextColor3 = PAL.Dim,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local masterCard: any = makePanel(ctx, page, 24, 82, 640, 74, { tinted = true, radius = 9 })
	addRail(masterCard, 74)
	makeIcon(masterCard, 16, 17, 40, "AF", true, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(220, 26), Font = FONT_HEAD, Text = "AUTO FIGHT", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(320, 14), Font = FONT_BODY, Text = "Runs the fight brain and humanized auto block together.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 31), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge: any = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 24), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel: any = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState: any = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 25), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch: any = makeSwitch(ctx, masterCard, 556, 21, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setEnabled) == "function" then
				pcall(ctx.api.setEnabled, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	local openSelector: any
	local closeSelector: any
	local selectTarget: any

	local targetCard: any = makePanel(ctx, page, 24, 164, 640, 180, { radius = 8 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "TARGET SELECTOR", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "AUTO OR LOCKED", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(targetCard, 16, 36, 608)

	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(140, 11), Font = FONT_BOLD, Text = "CURRENT TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local modeChip: any = new("Frame", {
		Name = "ModeChip",
		Active = false,
		BackgroundColor3 = PAL.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(500, 45),
		Size = UDim2.fromOffset(124, 22),
		ZIndex = 5,
	}, targetCard)
	rounded(modeChip, 5)
	local modeChipStroke: any = stroke(modeChip, PAL.AccentDeep, 1)
	local modeChipLabel: any = makeLabel({ Parent = modeChip, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_BOLD, Text = "AUTO", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local currentTargetLabel: any = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 58), Size = UDim2.fromOffset(470, 26), Font = FONT_HEAD, Text = "Nearest Enemy", TextColor3 = PAL.Text, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	local currentTargetSub: any = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 86), Size = UDim2.fromOffset(608, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 108), Size = UDim2.fromOffset(300, 11), Font = FONT_BOLD, Text = "SELECT A TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local selectorButton: any = makeActionButton(ctx, targetCard, 16, 124, 300, 42, "TARGET SELECTOR", "accent", function()
		openSelector()
	end, { fontSize = 11 })
	local autoButton: any = makeActionButton(ctx, targetCard, 328, 124, 296, 42, "AUTO", "default", function()
		if type(ctx.api.setTargetMode) == "function" then
			pcall(ctx.api.setTargetMode, "Auto")
		end
		closeSelector()
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, { fontSize = 11 })

	local statusCard: any = makePanel(ctx, page, 24, 358, 640, 92, { radius = 8 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 20), Font = FONT_HEAD, Text = "TARGET STATUS", TextColor3 = PAL.Text, TextSize = 15, ZIndex = 5 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(480, 14), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "READ ONLY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statusCard, 16, 34, 608)
	local statusModeValue: any = makeStatRow(statusCard, 44, "MODE", 104, 140, 11, 16, 80)
	local statusEnemiesValue: any = makeStatRow(statusCard, 66, "ENEMIES", 104, 140, 11, 16, 80)
	local statusTargetValue: any = makeStatRow(statusCard, 44, "TARGET", 370, 254, 11, 264, 96)
	local statusPlanValue: any = makeStatRow(statusCard, 66, "ACTIVE PLAN", 370, 254, 11, 264, 96)

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(24, 462),
		Size = UDim2.fromOffset(640, 40),
		Font = FONT_BODY,
		Text = "AUTO picks the nearest enemy and keeps fighting it until it is down. TARGET SELECTOR locks one player or the dummy and ignores everyone else. Auto and Target cannot be active together.",
		TextColor3 = PAL.Dim,
		TextSize = 9,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 5,
	})

	local awakeCard: any = makePanel(ctx, page, 24, 506, 640, 38, { radius = 8 })
	makeLabel({ Parent = awakeCard, Position = UDim2.fromOffset(16, 11), Size = UDim2.fromOffset(150, 18), Font = FONT_HEAD, Text = "AWAKENING", TextColor3 = PAL.Text, TextSize = 13, ZIndex = 5 })
	local awakeSwitch: any = makeSwitch(ctx, awakeCard, 176, 3, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setUltimate) == "function" then
				pcall(ctx.api.setUltimate, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})
	local awakeModes: any = {
		{ mode = "Auto", label = "AUTO", x = 342, w = 74 },
		{ mode = "Recover", label = "RECOVER", x = 420, w = 92 },
		{ mode = "Counter", label = "COUNTER", x = 516, w = 92 },
	}
	for _, item in ipairs(awakeModes) do
		makeChoiceChip(ctx, awakeCard, item.x, 8, item.w, 22, item.label, function(): boolean
			return (config.Fights.UltimateMode or "Auto") == item.mode
		end, function()
			if type(ctx.api.setUltimate) == "function" then
				pcall(ctx.api.setUltimate, nil, item.mode)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end, 8)
	end
	addRefresher(ctx, function()
		awakeSwitch.set(config.Fights.UseUltimate == true, false)
	end)

	local modal: any = new("Frame", {
		Name = "TargetModal",
		Active = true,
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 0.18,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(688, 548),
		Visible = false,
		ZIndex = 40,
	}, page)
	local modalPanel: any = new("Frame", {
		Name = "Panel",
		Active = false,
		BackgroundColor3 = PAL.Surface,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(64, 48),
		Size = UDim2.fromOffset(560, 452),
		ZIndex = 41,
	}, modal)
	rounded(modalPanel, 10)
	stroke(modalPanel, PAL.Edge, 1)
	paintGradient(modalPanel, Color3.fromRGB(35, 39, 52), Color3.fromRGB(13, 15, 21), 90)
	makeLabel({ Parent = modalPanel, Position = UDim2.fromOffset(20, 12), Size = UDim2.fromOffset(300, 24), Font = FONT_HEAD, Text = "TARGET SELECTOR", TextColor3 = PAL.Text, TextSize = 19, ZIndex = 44 })
	makeLabel({ Parent = modalPanel, Position = UDim2.fromOffset(20, 38), Size = UDim2.fromOffset(320, 11), Font = FONT_BOLD, Text = "PLAYERS IN SERVER + DUMMY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 44 })
	makeActionButton(ctx, modalPanel, 468, 14, 76, 26, "CLOSE", "ghost", function()
		closeSelector()
	end, { fontSize = 8 })
	addDivider(modalPanel, 16, 66, 528)

	local listFrame: any = new("ScrollingFrame", {
		Name = "TargetList",
		Active = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 74),
		Size = UDim2.fromOffset(528, 350),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = PAL.AccentDeep,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		ZIndex = 44,
	}, modalPanel)
	local emptyLabel: any = makeLabel({
		Parent = listFrame,
		Position = UDim2.fromOffset(8, 16),
		Size = UDim2.fromOffset(480, 24),
		Font = FONT_BODY,
		Text = "No other players or dummy found in this server.",
		TextColor3 = PAL.Muted,
		TextSize = 10,
		Visible = false,
		ZIndex = 45,
	})
	makeLabel({ Parent = modalPanel, Position = UDim2.fromOffset(16, 432), Size = UDim2.fromOffset(528, 12), Font = FONT_BOLD, Text = "Selecting a target turns Auto off. AUTO turns the lock off.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 44 })

	local selectorOpen: any = false
	local rowCache: any = {}

	local paintRow: any

	paintRow = function(row: any, hover: boolean)
		if row.active then
			row.button.BackgroundColor3 = PAL.AccentTint
			row.buttonStroke.Color = PAL.AccentDeep
			row.nameLabel.TextColor3 = PAL.Text
			row.tagLabel.TextColor3 = PAL.AccentSoft
		elseif not row.selectable then
			row.button.BackgroundColor3 = PAL.Surface
			row.buttonStroke.Color = PAL.StrokeSoft
			row.nameLabel.TextColor3 = PAL.Muted
			row.tagLabel.TextColor3 = PAL.Dim
		elseif hover then
			row.button.BackgroundColor3 = PAL.RaisedHover
			row.buttonStroke.Color = PAL.AccentSoft
			row.nameLabel.TextColor3 = PAL.Text
			row.tagLabel.TextColor3 = PAL.AccentSoft
		else
			row.button.BackgroundColor3 = PAL.Raised
			row.buttonStroke.Color = PAL.StrokeSoft
			row.nameLabel.TextColor3 = PAL.Text
			row.tagLabel.TextColor3 = PAL.Muted
		end
	end

	local makeRow: any

	makeRow = function(key: string)
		local button: any = makeButton({
			Parent = listFrame,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(512, 48),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 45,
		})
		rounded(button, 6)
		local buttonStroke: any = stroke(button, PAL.StrokeSoft, 1)
		local avatar: any = new("Frame", {
			Name = "Badge",
			Active = false,
			BackgroundColor3 = PAL.White,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(10, 8),
			Size = UDim2.fromOffset(32, 32),
			ZIndex = 46,
		}, button)
		rounded(avatar, 8)
		stroke(avatar, PAL.AccentDeep, 1)
		paintGradient(avatar, Color3.fromRGB(58, 18, 26), PAL.BaseDeep, 90)
		local initialLabel: any = makeLabel({ Parent = avatar, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "?", TextColor3 = PAL.AccentSoft, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 47 })
		local nameLabel: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 7), Size = UDim2.fromOffset(330, 18), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local subLabel: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(380, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local tagLabel: any = makeLabel({ Parent = button, Position = UDim2.fromOffset(420, 16), Size = UDim2.fromOffset(78, 14), Font = FONT_HEAD, Text = "", TextColor3 = PAL.Muted, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 46 })
		local row: {[string]: any} = {
			key = key,
			button = button,
			buttonStroke = buttonStroke,
			initialLabel = initialLabel,
			nameLabel = nameLabel,
			subLabel = subLabel,
			tagLabel = tagLabel,
			active = false,
			selectable = true,
			hover = false,
			dataKey = "",
			dataLabel = "",
		}
		attachPress(ctx, button)
		track(ctx, button.MouseEnter, function()
			row.hover = true
			paintRow(row, true)
		end)
		track(ctx, button.MouseLeave, function()
			row.hover = false
			paintRow(row, false)
		end)
		track(ctx, button.Activated, function()
			if row.selectable and row.dataKey ~= "" then
				selectTarget(row.dataKey, row.dataLabel)
			end
		end)
		return row
	end

	openSelector = function()
		selectorOpen = true
		modal.Visible = true
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end
	closeSelector = function()
		selectorOpen = false
		modal.Visible = false
	end
	selectTarget = function(key: string, label: string)
		if type(ctx.api.setTargetMode) == "function" then
			pcall(ctx.api.setTargetMode, "Target", key, label)
		end
		closeSelector()
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end

	addRefresher(ctx, function()
		local fightOn: any = config.Fights.Enabled == true
		local trainingOn: any = config.Brain.Training == true
		local locked: any = config.Fights.TargetMode == "Target"
		local brain: any = readBrainStats(ctx)

		masterSwitch.set(fightOn, false)
		masterState.Text = fightOn and "ON" or "OFF"
		masterState.TextColor3 = fightOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.Toggle)
		headerState.Text = fightOn and (trainingOn and "TRAINING" or (locked and "LOCKED" or "ARMED")) or "OFFLINE"
		headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim

		if locked then
			local label: any = tostring(config.Fights.TargetLabel or "")
			if label == "" then
				label = tostring(config.Fights.TargetKey or "Selected Target")
			end
			currentTargetLabel.Text = label
			currentTargetSub.Text = "Locked to one target. Waits if it dies or respawns and ignores everyone else."
			modeChipLabel.Text = "LOCKED"
			modeChipLabel.TextColor3 = PAL.Text
			modeChip.BackgroundColor3 = PAL.AccentDeep
			modeChipStroke.Color = PAL.Accent
			selectorButton.setText("TARGET SELECTOR  [ACTIVE]")
			autoButton.setText("AUTO")
		else
			local liveTarget: any = tostring(brain.target or "none")
			if liveTarget ~= "" and liveTarget ~= "none" then
				currentTargetLabel.Text = liveTarget
			else
				currentTargetLabel.Text = "Nearest Enemy"
			end
			currentTargetSub.Text = "Fights the nearest enemy and sticks to it until it is down."
			modeChipLabel.Text = "AUTO"
			modeChipLabel.TextColor3 = PAL.AccentSoft
			modeChip.BackgroundColor3 = PAL.AccentTint
			modeChipStroke.Color = PAL.AccentDeep
			selectorButton.setText("TARGET SELECTOR")
			autoButton.setText("AUTO  [ACTIVE]")
		end

		statusModeValue.Text = locked and "TARGET" or "AUTO"
		statusModeValue.TextColor3 = locked and PAL.AccentSoft or PAL.Text
		local enemies: any = tonumber(brain.enemies) or 0
		statusEnemiesValue.Text = enemies == 1 and "1 enemy" or string.format("%d enemies", enemies)
		statusEnemiesValue.TextColor3 = enemies > 0 and PAL.Text or PAL.Dim
		local shownTarget: any = tostring(brain.target or "none")
		if shownTarget == "" or shownTarget == "none" then
			if locked and tostring(config.Fights.TargetLabel or "") ~= "" then
				shownTarget = "waiting for " .. tostring(config.Fights.TargetLabel)
			else
				shownTarget = "--"
			end
		end
		statusTargetValue.Text = shownTarget
		statusTargetValue.TextColor3 = shownTarget == "--" and PAL.Dim or PAL.Text
		local planText: any = tostring(brain.activePlan or "none")
		if planText == "" or planText == "none" then
			statusPlanValue.Text = "--"
			statusPlanValue.TextColor3 = PAL.Dim
		else
			statusPlanValue.Text = planText
			statusPlanValue.TextColor3 = PAL.AccentSoft
		end

		modal.Visible = selectorOpen
		if selectorOpen then
			local roster: any = {}
			if ctx.api and ctx.api.world and type(ctx.api.world.roster) == "function" then
				local okRoster, result = pcall(ctx.api.world.roster)
				if okRoster and type(result) == "table" then
					roster = result
				end
			end
			local seenKeys: any = {}
			local selectableCount: any = 0
			local index: any = 0
			for _, entry in ipairs(roster) do
				local entryType: any = type(entry)
				if entryType == "table" then
					local key: any = tostring(entry.key or "")
					if key ~= "" and not seenKeys[key] then
						seenKeys[key] = true
						local row: any = rowCache[key]
						if row == nil then
							row = makeRow(key)
							rowCache[key] = row
						end
						local kind: any = tostring(entry.kind or "player")
						local label: any = tostring(entry.label or "Unknown")
						local selectable: any = kind ~= "self"
						local active: any = locked and tostring(config.Fights.TargetKey or "") == key
						local alive: any = entry.alive == true
						local health: any = tonumber(entry.health) or 0
						local maxHealth: any = tonumber(entry.maxHealth) or 0
						local distance: any = tonumber(entry.distance) or 0
						row.dataKey = key
						row.dataLabel = label
						row.selectable = selectable
						row.active = active
						row.nameLabel.Text = label
						row.initialLabel.Text = string.upper(string.sub(label, 1, 1))
						if row.initialLabel.Text == "" then
							row.initialLabel.Text = "?"
						end
						if not selectable then
							row.subLabel.Text = "Local player - cannot be targeted"
							row.tagLabel.Text = "YOU"
						elseif not alive then
							row.subLabel.Text = "DOWN - waiting for respawn"
							row.tagLabel.Text = active and "TARGET" or (kind == "dummy" and "DUMMY" or "PLAYER")
							selectableCount += 1
						else
							row.subLabel.Text = string.format("%d / %d HP  -  %.0f studs away", roundValue(health), roundValue(maxHealth), distance)
							row.tagLabel.Text = active and "TARGET" or (kind == "dummy" and "DUMMY" or "PLAYER")
							selectableCount += 1
						end
						row.button.Position = UDim2.fromOffset(0, index * 54)
						row.button.LayoutOrder = index
						paintRow(row, row.hover)
						index += 1
					end
				end
			end
			for key, row in pairs(rowCache) do
				if not seenKeys[key] then
					row.button:Destroy()
					rowCache[key] = nil
				end
			end
			listFrame.CanvasSize = UDim2.fromOffset(0, math.max(1, index) * 54)
			emptyLabel.Visible = selectableCount == 0
		end
	end)
end

local saveBrainFromGui: any

saveBrainFromGui = function(ctx: any)
	local saved: any = false
	if ctx.api and type(ctx.api.saveBrain) == "function" then
		local okCall, result = pcall(ctx.api.saveBrain)
		saved = okCall and result == true
	end
	if saved then
		notify(ctx, "Brain data saved.", PAL.Success)
	else
		notify(ctx, "Save unavailable: file access is not enabled in this executor.", PAL.Ember)
	end
end

local formatSeconds: any

formatSeconds = function(v: number): string
	return string.format("%.2fs", v)
end

local formatMillis: any

formatMillis = function(v: number): string
	return string.format("%.3fs", v)
end

local formatPct: any

formatPct = function(v: number): string
	return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local buildBlockHumanLeft: any

buildBlockHumanLeft = function(ctx: any, card: any, config: any)
	makeSlider(ctx, card, 16, 38, 290, {
		label = "REACTION MIN",
		min = 0.04,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.ReactionMin,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.ReactionMin
		end,
		onChanged = function(v: number)
			config.AutoBlock.ReactionMin = v
			if (tonumber(config.AutoBlock.ReactionMax) or 0) < v then
				config.AutoBlock.ReactionMax = v
			end
		end,
	})
	makeSlider(ctx, card, 16, 63, 290, {
		label = "REACTION MAX",
		min = 0.06,
		max = 0.40,
		step = 0.01,
		value = config.AutoBlock.ReactionMax,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.ReactionMax
		end,
		onChanged = function(v: number)
			config.AutoBlock.ReactionMax = v
			if (tonumber(config.AutoBlock.ReactionMin) or 0) > v then
				config.AutoBlock.ReactionMin = v
			end
		end,
	})
	makeSlider(ctx, card, 16, 88, 290, {
		label = "SLOW CHANCE",
		min = 0,
		max = 0.5,
		step = 0.01,
		value = config.AutoBlock.SlowChance,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatPct,
		get = function()
			return config.AutoBlock.SlowChance
		end,
		onChanged = function(v: number)
			config.AutoBlock.SlowChance = v
		end,
	})
	makeSlider(ctx, card, 16, 113, 290, {
		label = "SLOW EXTRA MAX",
		min = 0,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.SlowExtraMax,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.SlowExtraMax
		end,
		onChanged = function(v: number)
			config.AutoBlock.SlowExtraMax = v
		end,
	})
end

local buildBlockHumanRight: any

buildBlockHumanRight = function(ctx: any, card: any, config: any)
	makeSlider(ctx, card, 334, 38, 290, {
		label = "MISS CHANCE",
		min = 0,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.MissChance,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatPct,
		get = function()
			return config.AutoBlock.MissChance
		end,
		onChanged = function(v: number)
			config.AutoBlock.MissChance = v
		end,
	})
	makeSlider(ctx, card, 334, 63, 290, {
		label = "HOLD JITTER",
		min = 0,
		max = 0.15,
		step = 0.005,
		value = config.AutoBlock.HoldJitter,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatMillis,
		get = function()
			return config.AutoBlock.HoldJitter
		end,
		onChanged = function(v: number)
			config.AutoBlock.HoldJitter = v
		end,
	})
	makeSlider(ctx, card, 334, 88, 290, {
		label = "COUNTER MIN DELAY",
		min = 0,
		max = 0.30,
		step = 0.01,
		value = config.AutoBlock.CounterDelayMin,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.CounterDelayMin
		end,
		onChanged = function(v: number)
			config.AutoBlock.CounterDelayMin = v
			if (tonumber(config.AutoBlock.CounterDelayMax) or 0) < v then
				config.AutoBlock.CounterDelayMax = v
			end
		end,
	})
	makeSlider(ctx, card, 334, 113, 290, {
		label = "COUNTER MAX DELAY",
		min = 0,
		max = 0.40,
		step = 0.01,
		value = config.AutoBlock.CounterDelayMax,
		height = 24,
		labelH = 10,
		valueSize = 11,
		knob = 10,
		format = formatSeconds,
		get = function()
			return config.AutoBlock.CounterDelayMax
		end,
		onChanged = function(v: number)
			config.AutoBlock.CounterDelayMax = v
			if (tonumber(config.AutoBlock.CounterDelayMin) or 0) > v then
				config.AutoBlock.CounterDelayMin = v
			end
		end,
	})
end

local buildBlockHumanCard: any

buildBlockHumanCard = function(ctx: any, page: any, config: any): any
	local humanCard: any = makePanel(ctx, page, 24, 390, 640, 140, { radius = 8 })
	makeLabel({ Parent = humanCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "HUMANIZATION", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local defaultsButton: any = makeActionButton(ctx, humanCard, 438, 7, 74, 22, "DEFAULTS", "default", function()
		local defaults: any = SSF.Defaults and SSF.Defaults.AutoBlock
		if defaults then
			for key, value in pairs(defaults) do
				if key ~= "Enabled" then
					config.AutoBlock[key] = value
				end
			end
		end
		if ctx.api.autoblock and type(ctx.api.autoblock.setHumanize) == "function" then
			pcall(ctx.api.autoblock.setHumanize, config.AutoBlock.Humanize == true)
		end
		notify(ctx, "Auto block tuning reset to defaults.", PAL.AccentSoft)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, { fontSize = 8, radius = 5 })
	defaultsButton.label.Text = "DEFAULTS"
	makeLabel({ Parent = humanCard, Position = UDim2.fromOffset(514, 13), Size = UDim2.fromOffset(62, 10), Font = FONT_BOLD, Text = "HUMANIZE", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local humanSwitch: any = makeSwitch(ctx, humanCard, 580, 7, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = config.AutoBlock.Humanize == true,
		onChanged = function(on: boolean)
			config.AutoBlock.Humanize = on
			if ctx.api.autoblock and type(ctx.api.autoblock.setHumanize) == "function" then
				pcall(ctx.api.autoblock.setHumanize, on)
			end
		end,
	})
	addDivider(humanCard, 16, 34, 608)
	buildBlockHumanLeft(ctx, humanCard, config)
	buildBlockHumanRight(ctx, humanCard, config)
	return humanSwitch
end

local buildBlock: any

buildBlock = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "03", "BLOCK", "HUMANIZED AUTO BLOCK", "block")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 11),
		Size = UDim2.fromOffset(170, 12),
		Font = FONT_BOLD,
		Text = "BLOCK STATUS",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local headerState: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 25),
		Size = UDim2.fromOffset(170, 24),
		Font = FONT_HEAD,
		Text = "OFFLINE",
		TextColor3 = PAL.Dim,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local masterCard: any = makePanel(ctx, page, 24, 82, 640, 70, { tinted = true, radius = 9 })
	addRail(masterCard, 70)
	makeIcon(masterCard, 16, 16, 38, "AB", false, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(300, 26), Font = FONT_HEAD, Text = "AUTO BLOCK MASTER", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(310, 14), Font = FONT_BODY, Text = "Humanized reactions adapted from Ayer's M1AutoBlock.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 29), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge: any = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 23), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel: any = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "B", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState: any = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 23), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch: any = makeSwitch(ctx, masterCard, 556, 19, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setAutoBlock) == "function" then
				pcall(ctx.api.setAutoBlock, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	local triggerCard: any = makePanel(ctx, page, 24, 160, 640, 102, { radius = 8 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BLOCK TRIGGERS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "WHAT TO REACT TO", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(triggerCard, 16, 34, 608)
	local triggers: any = {
		{ field = "blockM1", label = "M1 PUNCHES" },
		{ field = "blockDash", label = "DASH ATTACKS" },
		{ field = "blockConsecutivePunches", label = "CONSECUTIVE PUNCHES" },
	}
	for index, item in ipairs(triggers) do
		local fieldName: string = item.field
		local column: any = (index - 1) % 3
		local row: any = math.floor((index - 1) / 3)
		local cellX: any = 16 + column * 204
		local cellY: any = 43 + row * 29
		makeMiniToggle(ctx, triggerCard, cellX, cellY, 192, item.label, nil, function()
			return config.AutoBlock[fieldName] == true
		end, function(on: boolean)
			config.AutoBlock[fieldName] = on == true
		end, { compact = true, labelSize = 9 })
	end

	local behaviorCard: any = makePanel(ctx, page, 24, 270, 640, 112, { radius = 8 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BEHAVIOR", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "DEFENSE LOGIC", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(behaviorCard, 16, 34, 608)
	local behaviorToggles: any = {
		{ field = "facingCheck", label = "FACING CHECK", sub = "Front arc only" },
		{ field = "autoM1", label = "COUNTER M1", sub = "Reply after block" },
		{ field = "rotate", label = "AUTO ROTATE", sub = "Face the attacker" },
	}
	for index, item in ipairs(behaviorToggles) do
		local fieldName: string = item.field
		local cellX: any = 16 + (index - 1) * 204
		makeMiniToggle(ctx, behaviorCard, cellX, 42, 192, item.label, item.sub, function()
			return config.AutoBlock[fieldName] == true
		end, function(on: boolean)
			config.AutoBlock[fieldName] = on == true
		end)
	end
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(16, 82), Size = UDim2.fromOffset(120, 12), Font = FONT_BOLD, Text = "ROTATION METHOD", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	makeChoiceChip(ctx, behaviorCard, 148, 75, 110, 24, "BodyGyro", function()
		return config.AutoBlock.rotateMethod == "BodyGyro"
	end, function()
		config.AutoBlock.rotateMethod = "BodyGyro"
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end)
	makeChoiceChip(ctx, behaviorCard, 266, 75, 100, 24, "Camera", function()
		return config.AutoBlock.rotateMethod == "Camera"
	end, function()
		config.AutoBlock.rotateMethod = "Camera"
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end)
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(390, 80), Size = UDim2.fromOffset(234, 12), Font = FONT_BODY, Text = "Selects how the body turns toward threats.", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local humanSwitch: any = buildBlockHumanCard(ctx, page, config)

	addRefresher(ctx, function()
		local autoOn: any = config.AutoBlock.Enabled == true
		masterSwitch.set(autoOn, false)
		masterState.Text = autoOn and "ON" or "OFF"
		masterState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.AutoBlock)
		headerState.Text = autoOn and "ACTIVE" or "OFFLINE"
		headerState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Dim
		humanSwitch.set(config.AutoBlock.Humanize == true, false)
	end)
end
local BRAIN_FOCUS_CATS: any = { "sideDashes", "dashes", "combos", "normalPunch", "consecutivePunches", "shove", "uppercut" }

local brainLearnAll: any

brainLearnAll = function(config: any): boolean
	return config.Brain.LearnEverything ~= false
end

local brainEnsureFocusTypes: any

brainEnsureFocusTypes = function(config: any): any
	if type(config.Brain.TrainTypes) ~= "table" then
		config.Brain.TrainTypes = {}
	end
	return config.Brain.TrainTypes
end

local brainLearnEverything: any

brainLearnEverything = function(ctx: any, config: any)
	config.Brain.LearnEverything = true
	local types: any = brainEnsureFocusTypes(config)
	for _, cat in ipairs(BRAIN_FOCUS_CATS) do
		types[cat] = true
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local brainCategoryActive: any

brainCategoryActive = function(config: any, cat: string): boolean
	if brainLearnAll(config) then
		return true
	end
	local types: any = config.Brain.TrainTypes
	return type(types) == "table" and types[cat] == true
end

local brainFocusStatus: any

brainFocusStatus = function(config: any): string
	if brainLearnAll(config) then
		return "ALL CATEGORIES"
	end
	local selected: any = 0
	local types: any = config.Brain.TrainTypes
	if type(types) == "table" then
		for _, cat in ipairs(BRAIN_FOCUS_CATS) do
			if types[cat] == true then
				selected += 1
			end
		end
	end
	return string.format("%d / %d SELECTED", selected, #BRAIN_FOCUS_CATS)
end

local brainToggleFocusCategory: any

brainToggleFocusCategory = function(ctx: any, config: any, cat: string)
	local types: any = brainEnsureFocusTypes(config)
	if brainLearnAll(config) then
		config.Brain.LearnEverything = false
		for _, key in ipairs(BRAIN_FOCUS_CATS) do
			types[key] = key == cat
		end
	else
		types[cat] = not (types[cat] == true)
		local allSelected: any = true
		for _, key in ipairs(BRAIN_FOCUS_CATS) do
			if types[key] ~= true then
				allSelected = false
				break
			end
		end
		if allSelected then
			config.Brain.LearnEverything = true
		end
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local refreshBrainPanelState: any

refreshBrainPanelState = function(ctx: any, config: any, refs: any)
	local fightOn: any = config.Fights.Enabled == true
	local trainingOn: any = config.Brain.Training == true
	refs.trainingSwitch.set(trainingOn, false)
	refs.trainingState.Text = trainingOn and "ON" or "OFF"
	refs.trainingState.TextColor3 = trainingOn and PAL.Success or PAL.Muted

	local recStats: any = {}
	local api: any = ctx.api
	if api and api.recorder and type(api.recorder.getStats) == "function" then
		local okRec, resultRec = pcall(api.recorder.getStats)
		if okRec and type(resultRec) == "table" then
			recStats = resultRec
		end
	end
	local recorderOn: any = config.Recorder ~= nil and config.Recorder.Enabled == true
	local recordingNow: any = recStats.recording == true
	refs.recSwitch.set(recorderOn, false)
	if not recorderOn then
		refs.recState.Text = "OFF"
		refs.recState.TextColor3 = PAL.Muted
	elseif recordingNow then
		refs.recState.Text = "REC"
		refs.recState.TextColor3 = PAL.Success
	else
		refs.recState.Text = "PAUSED"
		refs.recState.TextColor3 = PAL.AccentSoft
	end

	refs.headerState.Text = fightOn and (trainingOn and "TRAINING" or "FIGHTING") or "IDLE"
	refs.headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim
	refs.focusHint.Text = brainFocusStatus(config)

	local now: any = os.clock()
	refs.resetButton.setText(now < (ctx.resetArmedUntil or 0) and "CONFIRM RESET" or "RESET LEARNING")
	refs.clearButton.setText(now < (ctx.recorderClearArmedUntil or 0) and "CONFIRM CLEAR" or "CLEAR MY INPUTS")
	local recLine: any = recorderOn and (recordingNow and "recording" or "paused in fight") or "recorder off"
	refs.actionHint.Text = string.format(
		"%s | %d inputs, %d patterns | %s",
		trainingOn and "Learning ON" or "Learning PAUSED",
		math.floor(tonumber(recStats.events) or 0),
		math.floor(tonumber(recStats.patterns) or 0),
		recLine
	)
	refs.actionHint.TextColor3 = trainingOn and PAL.Success or PAL.Dim
end

local refreshBrainPanelStats: any

refreshBrainPanelStats = function(ctx: any, statLabels: any)
	local stats: any = readBrainStats(ctx)
	statLabels.fights.Text = tostring(roundValue(stats.fights or 0))
	statLabels.wins.Text = tostring(roundValue(stats.wins or 0))
	statLabels.losses.Text = tostring(roundValue(stats.losses or 0))
	statLabels.kills.Text = tostring(roundValue(stats.kills or 0))
	statLabels.deaths.Text = tostring(roundValue(stats.deaths or 0))
	statLabels.damageDealt.Text = formatCount(stats.damageDealt or 0)
	local avg: any = tonumber(stats.avgReward) or 0
	statLabels.avgReward.Text = formatReward(avg)
	if avg > 0 then
		statLabels.avgReward.TextColor3 = PAL.Success
	elseif avg < 0 then
		statLabels.avgReward.TextColor3 = PAL.AccentSoft
	else
		statLabels.avgReward.TextColor3 = PAL.Text
	end
	statLabels.contextCount.Text = tostring(roundValue(stats.contextCount or 0))
	local lastPlan: any = stats.lastPlan
	if type(lastPlan) == "string" and lastPlan ~= "" and lastPlan ~= "none" then
		statLabels.lastPlan.Text = truncate(lastPlan, 16)
		statLabels.lastPlan.TextColor3 = PAL.AccentSoft
	else
		statLabels.lastPlan.Text = "--"
		statLabels.lastPlan.TextColor3 = PAL.Dim
	end
end

local refreshBrainPanelPlans: any

refreshBrainPanelPlans = function(ctx: any, contextLabel: any, planRows: any, planEmpty: any, rowCount: number)
	local stats: any = readBrainStats(ctx)
	contextLabel.Text = "CONTEXT " .. tostring(roundValue(stats.contextCount or 0))

	local scores: any = {}
	local api: any = ctx.api
	if api and api.brain and type(api.brain.getPlanScores) == "function" then
		local okScores, result = pcall(api.brain.getPlanScores)
		if okScores and type(result) == "table" then
			scores = result
		end
	end
	table.sort(scores, function(a: any, b: any): boolean
		return (tonumber(a.ucb) or 0) > (tonumber(b.ucb) or 0)
	end)
	planEmpty.Visible = #scores == 0
	for index = 1, rowCount do
		local row: any = planRows[index]
		local entry: any = scores[index]
		if entry then
			row.root.Visible = true
			row.root.BackgroundTransparency = index == 1 and 0.78 or 1
			local eligible: any = entry.eligible == true
			row.name.Text = tostring(entry.name or entry.id or "plan")
			row.name.TextColor3 = eligible and PAL.Text or PAL.Dim
			row.plays.Text = tostring(roundValue(entry.plays or 0))
			row.plays.TextColor3 = eligible and PAL.Muted or PAL.Dim
			row.mean.Text = string.format("%+.2f", tonumber(entry.mean) or 0)
			row.mean.TextColor3 = (tonumber(entry.mean) or 0) >= 0 and PAL.Text or PAL.AccentSoft
			row.ucb.Text = string.format("%+.2f", tonumber(entry.ucb) or 0)
			row.ucb.TextColor3 = eligible and PAL.AccentSoft or PAL.Dim
			row.dot.BackgroundColor3 = eligible and PAL.Success or PAL.Dim
		else
			row.root.Visible = false
		end
	end
end

local refreshBrainPanel: any

refreshBrainPanel = function(ctx: any, config: any, refs: any)
	refreshBrainPanelState(ctx, config, refs)
	refreshBrainPanelStats(ctx, refs.statLabels)
	refreshBrainPanelPlans(ctx, refs.contextLabel, refs.planRows, refs.planEmpty, refs.rowCount)
end

local buildBrain: any

buildBrain = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "04", "BRAIN", "SELF-LEARNING FIGHT PLANNER", "brain")

	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 11),
		Size = UDim2.fromOffset(170, 12),
		Font = FONT_BOLD,
		Text = "BRAIN STATE",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})
	local headerState: any = makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(470, 25),
		Size = UDim2.fromOffset(170, 24),
		Font = FONT_HEAD,
		Text = "IDLE",
		TextColor3 = PAL.Dim,
		TextSize = 19,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 5,
	})

	local trainingCard: any = makePanel(ctx, page, 24, 76, 640, 82, { tinted = true, radius = 9 })
	addRail(trainingCard, 82)
	makeIcon(trainingCard, 16, 19, 40, "BR", true, 8)
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(120, 22), Font = FONT_HEAD, Text = "TRAINING MODE", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 31), Size = UDim2.fromOffset(120, 46), Font = FONT_BODY, Text = "ON updates plan values after every fight. OFF freezes learning.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local trainingState: any = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(190, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local trainingSwitch: any = makeSwitch(ctx, trainingCard, 242, 23, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setTraining) == "function" then
				pcall(ctx.api.setTraining, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	new("Frame", {
		Name = "CardSplit",
		Active = false,
		BackgroundColor3 = PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(320, 14),
		Size = UDim2.fromOffset(1, 50),
		ZIndex = 4,
	}, trainingCard)

	makeIcon(trainingCard, 336, 19, 40, "IN", true, 8)
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 8), Size = UDim2.fromOffset(120, 22), Font = FONT_HEAD, Text = "LEARN FROM ME", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 31), Size = UDim2.fromOffset(120, 46), Font = FONT_BODY, Text = "ON records your manual inputs and mines combo rhythms to bias the brain.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local recState: any = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(510, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local recSwitch: any = makeSwitch(ctx, trainingCard, 562, 23, {
		on = false,
		onChanged = function(on: boolean)
			if type(ctx.api.setRecorder) == "function" then
				pcall(ctx.api.setRecorder, on)
			end
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end,
	})

	local focusCard: any = makePanel(ctx, page, 24, 162, 640, 82, { radius = 8 })
	makeLabel({ Parent = focusCard, Position = UDim2.fromOffset(16, 8), Size = UDim2.fromOffset(240, 18), Font = FONT_HEAD, Text = "TRAINING FOCUS", TextColor3 = PAL.Text, TextSize = 14, ZIndex = 5 })
	local focusHint: any = makeLabel({ Parent = focusCard, Position = UDim2.fromOffset(300, 10), Size = UDim2.fromOffset(324, 12), Font = FONT_BOLD, Text = brainFocusStatus(config), TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(focusCard, 16, 27, 608)
	makeChoiceChip(ctx, focusCard, 16, 34, 204, 21, "LEARN EVERYTHING", function()
		return brainLearnAll(config)
	end, function()
		brainLearnEverything(ctx, config)
	end)
	makeChoiceChip(ctx, focusCard, 228, 34, 140, 21, "SIDE DASHES", function(): boolean
		return brainCategoryActive(config, "sideDashes")
	end, function()
		brainToggleFocusCategory(ctx, config, "sideDashes")
	end)
	makeChoiceChip(ctx, focusCard, 376, 34, 124, 21, "DASHES", function(): boolean
		return brainCategoryActive(config, "dashes")
	end, function()
		brainToggleFocusCategory(ctx, config, "dashes")
	end)
	makeChoiceChip(ctx, focusCard, 508, 34, 116, 21, "COMBOS", function(): boolean
		return brainCategoryActive(config, "combos")
	end, function()
		brainToggleFocusCategory(ctx, config, "combos")
	end)
	makeChoiceChip(ctx, focusCard, 16, 58, 146, 21, "NORMAL PUNCH", function(): boolean
		return brainCategoryActive(config, "normalPunch")
	end, function()
		brainToggleFocusCategory(ctx, config, "normalPunch")
	end)
	makeChoiceChip(ctx, focusCard, 170, 58, 134, 21, "CONSEC. PUNCHES", function(): boolean
		return brainCategoryActive(config, "consecutivePunches")
	end, function()
		brainToggleFocusCategory(ctx, config, "consecutivePunches")
	end)
	makeChoiceChip(ctx, focusCard, 312, 58, 158, 21, "SHOVE", function(): boolean
		return brainCategoryActive(config, "shove")
	end, function()
		brainToggleFocusCategory(ctx, config, "shove")
	end)
	makeChoiceChip(ctx, focusCard, 478, 58, 146, 21, "UPPERCUT", function(): boolean
		return brainCategoryActive(config, "uppercut")
	end, function()
		brainToggleFocusCategory(ctx, config, "uppercut")
	end)

	local tuneCard: any = makePanel(ctx, page, 24, 250, 640, 92, { radius = 8 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 6), Size = UDim2.fromOffset(220, 22), Font = FONT_HEAD, Text = "LEARNING TUNING", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(480, 13), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "CONFIG.BRAIN", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(tuneCard, 16, 30, 608)

	local tuneColumns: any = {
		{ field = "LearningRate", label = "LEARNING RATE", min = 0.05, max = 0.9, step = 0.05, format = "%.2f" },
		{ field = "Exploration", label = "EXPLORATION", min = 0, max = 0.3, step = 0.01, format = "%.2f" },
		{ field = "APMLimit", label = "APM LIMIT", min = 60, max = 600, step = 10, format = "%.0f" },
		{ field = "SaveEvery", label = "SAVE EVERY", min = 5, max = 100, step = 1, format = "%.0f" },
	}
	for index, item in ipairs(tuneColumns) do
		local fieldName: string = item.field
		local pattern: string = item.format
		makeSlider(ctx, tuneCard, 16 + (index - 1) * 156, 36, 140, {
			label = item.label,
			min = item.min,
			max = item.max,
			step = item.step,
			value = config.Brain[fieldName],
			height = 30,
			labelH = 12,
			labelSize = 8,
			valueSize = 11,
			valueW = 42,
			knob = 11,
			format = function(v: number): string
				return string.format(pattern, v)
			end,
			get = function()
				return config.Brain[fieldName]
			end,
			onChanged = function(v: number)
				config.Brain[fieldName] = v
			end,
		})
	end
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 72), Size = UDim2.fromOffset(608, 12), Font = FONT_BODY, Text = "Learning rate scales value updates. Exploration adds controlled variety. APM limit caps humanized actions per minute.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local statsCard: any = makePanel(ctx, page, 24, 348, 252, 144, { radius = 8 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "LIVE STATS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(160, 14), Size = UDim2.fromOffset(78, 11), Font = FONT_BOLD, Text = "SESSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statsCard, 14, 33, 224)

	local statDefs: any = {
		{ key = "fights", label = "FIGHTS" },
		{ key = "wins", label = "WINS" },
		{ key = "losses", label = "LOSSES" },
		{ key = "kills", label = "KILLS" },
		{ key = "deaths", label = "DEATHS" },
		{ key = "damageDealt", label = "DAMAGE DEALT" },
		{ key = "avgReward", label = "AVG REWARD" },
		{ key = "contextCount", label = "CONTEXTS" },
		{ key = "lastPlan", label = "LAST PLAN" },
	}
	local statLabels: any = {}
	for index, item in ipairs(statDefs) do
		local rowY: any = 38 + (index - 1) * 11
		makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, rowY + 1), Size = UDim2.fromOffset(96, 11), Font = FONT_BOLD, Text = item.label, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
		statLabels[item.key] = makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(112, rowY), Size = UDim2.fromOffset(126, 11), Font = FONT_HEAD, Text = "--", TextColor3 = PAL.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	end

	local plansCard: any = makePanel(ctx, page, 284, 348, 380, 144, { radius = 8 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(170, 22), Font = FONT_HEAD, Text = "PLAN SCORES", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local contextLabel: any = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(228, 15), Size = UDim2.fromOffset(138, 11), Font = FONT_BOLD, Text = "CONTEXT 0", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(plansCard, 14, 33, 352)

	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(120, 10), Font = FONT_BOLD, Text = "PLAN", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(166, 38), Size = UDim2.fromOffset(36, 10), Font = FONT_BOLD, Text = "PLAYS", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(204, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "MEAN", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(254, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "UCB", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local ROW_COUNT: any = 18
	local ROW_H: any = 17
	local planScroll: any = new("ScrollingFrame", {
		Name = "PlanScores",
		Active = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 49),
		Size = UDim2.fromOffset(356, 90),
		CanvasSize = UDim2.new(0, 0, 0, ROW_COUNT * ROW_H + 4),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = PAL.Accent,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5,
	}, plansCard)

	local planRows: any = {}
	for index = 1, ROW_COUNT do
		local row: any = new("Frame", {
			Name = "PlanRow" .. tostring(index),
			Active = false,
			BackgroundColor3 = PAL.AccentTint,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, (index - 1) * ROW_H),
			Size = UDim2.fromOffset(344, ROW_H - 1),
			ZIndex = 5,
		}, planScroll)
		rounded(row, 3)
		local nameLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(5, 2), Size = UDim2.fromOffset(146, 13), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 8, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
		local playsLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(154, 2), Size = UDim2.fromOffset(36, 13), Font = FONT_HEAD, Text = "0", TextColor3 = PAL.Muted, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local meanLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(192, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local ucbLabel: any = makeLabel({ Parent = row, Position = UDim2.fromOffset(242, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.AccentSoft, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local dot: any = new("Frame", { Name = "Eligible", Active = false, BackgroundColor3 = PAL.Dim, BorderSizePixel = 0, Position = UDim2.fromOffset(300, 5), Size = UDim2.fromOffset(5, 5), ZIndex = 6 }, row)
		rounded(dot, 3)
		planRows[index] = { root = row, name = nameLabel, plays = playsLabel, mean = meanLabel, ucb = ucbLabel, dot = dot }
	end
	local planEmpty: any = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(18, 60), Size = UDim2.fromOffset(330, 28), Font = FONT_BODY, Text = "No plan scores yet. Enable the fight brain to start learning.", TextColor3 = PAL.Dim, TextSize = 9, TextWrapped = true, Visible = false, ZIndex = 7 })

	makeActionButton(ctx, page, 24, 496, 132, 36, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 10 })
	local resetButton: any = makeActionButton(ctx, page, 164, 496, 148, 36, "RESET LEARNING", "danger", function()
		local now: any = os.clock()
		if now < (ctx.resetArmedUntil or 0) then
			ctx.resetArmedUntil = 0
			local cleared: any = false
			if type(ctx.api.resetBrain) == "function" then
				local ok, result = pcall(ctx.api.resetBrain)
				cleared = ok and result == true
			end
			notify(ctx, cleared and "Learning data reset." or "Could not reset learning data.", cleared and PAL.Ember or PAL.Dim)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		else
			ctx.resetArmedUntil = now + 2.5
			notify(ctx, "Click RESET LEARNING again to confirm.", PAL.Ember)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end, { fontSize = 10 })
	local clearButton: any = makeActionButton(ctx, page, 320, 496, 148, 36, "CLEAR MY INPUTS", "danger", function()
		local now: any = os.clock()
		if now < (ctx.recorderClearArmedUntil or 0) then
			ctx.recorderClearArmedUntil = 0
			local cleared: any = true
			if type(ctx.api.clearRecording) == "function" then
				local ok, result = pcall(ctx.api.clearRecording)
				cleared = ok and result == true
			end
			notify(ctx, cleared and "Saved inputs cleared." or "Could not clear saved inputs.", cleared and PAL.Ember or PAL.Dim)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		else
			ctx.recorderClearArmedUntil = now + 2.5
			notify(ctx, "Click CLEAR MY INPUTS again to confirm.", PAL.Ember)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end, { fontSize = 9 })
	local actionHint: any = makeLabel({ Parent = page, Position = UDim2.fromOffset(476, 497), Size = UDim2.fromOffset(188, 34), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 5 })

	local refs: any = {
		trainingSwitch = trainingSwitch,
		trainingState = trainingState,
		recSwitch = recSwitch,
		recState = recState,
		headerState = headerState,
		focusHint = focusHint,
		resetButton = resetButton,
		clearButton = clearButton,
		actionHint = actionHint,
		statLabels = statLabels,
		contextLabel = contextLabel,
		planRows = planRows,
		planEmpty = planEmpty,
		rowCount = ROW_COUNT,
	}
	addRefresher(ctx, function()
		refreshBrainPanel(ctx, config, refs)
	end)
end

local extrasModule: any

extrasModule = function(ctx: any): any
	local api: any = ctx.api
	if api and type(api.extras) == "table" then
		return api.extras
	end
	local root: any = SSF
	if root and type(root.Extras) == "table" then
		return root.Extras
	end
	return nil
end

local extrasRead: any

extrasRead = function(ctx: any, method: string): any
	local mod: any = extrasModule(ctx)
	if mod == nil or type(mod[method]) ~= "function" then
		return nil
	end
	local ok, result = pcall(mod[method])
	if ok and type(result) == "table" then
		return result
	end
	return nil
end

local extrasCall: any

extrasCall = function(ctx: any, method: string, ...: any): (boolean, any, any)
	local mod: any = extrasModule(ctx)
	if mod == nil or type(mod[method]) ~= "function" then
		return false, nil, nil
	end
	local packed: any = table.pack(pcall(mod[method], ...))
	if packed[1] ~= true then
		return false, nil, nil
	end
	return true, packed[2], packed[3]
end

local extrasFinish: any

extrasFinish = function(ctx: any, ok: boolean, message: string, color: Color3?)
	notify(ctx, message, color or (ok and PAL.Success or PAL.Ember))
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local extrasKeybindReport: any

extrasKeybindReport = function(ctx: any): any
	return extrasRead(ctx, "keybindReport")
end

local extrasKeybindHint: any

extrasKeybindHint = function(ctx: any): (string, Color3)
	local report: any = extrasKeybindReport(ctx)
	if report == nil then
		return "KEYBIND REPORT UNAVAILABLE", PAL.Dim
	end
	if report.valid == false then
		return truncate(string.upper(tostring(report.summary or "KEYBIND CONFLICT")), 64), PAL.AccentSoft
	end
	return "NO KEYBIND CONFLICTS - CLICK A KEYCAP, THEN PRESS A KEY", PAL.Dim
end

local extrasInvoke: any

extrasInvoke = function(ctx: any, method: string, failLabel: string, ...: any): (boolean, any, any)
	local okCall, first, second = extrasCall(ctx, method, ...)
	if not okCall then
		extrasFinish(ctx, false, failLabel .. " is unavailable in this build.", PAL.Ember)
		return false, nil, nil
	end
	local ok: any = first == true
	local message: any = type(second) == "string" and second or (ok and (failLabel .. " complete.") or (failLabel .. " failed."))
	extrasFinish(ctx, ok, message, ok and PAL.Success or PAL.Ember)
	return true, first, second
end

local extrasApplyProfile: any

extrasApplyProfile = function(ctx: any, id: string, label: string)
	local okCall, success, message = extrasCall(ctx, "applyProfile", id)
	if not okCall then
		local api: any = ctx.api
		if api and type(api.applyProfile) == "function" then
			local okApi, applied = pcall(api.applyProfile, id)
			okCall = true
			success = okApi and applied == true
			message = success and ("Applied " .. label .. " profile. Masters stay off.") or "Profile apply failed."
		end
	end
	if not okCall then
		extrasFinish(ctx, false, "Profile apply is unavailable in this build.", PAL.Ember)
		return
	end
	local ok: any = success == true
	local text: any = type(message) == "string" and message or (ok and ("Applied " .. label .. " profile.") or "Profile apply failed.")
	extrasFinish(ctx, ok, text, ok and PAL.Success or PAL.Ember)
end

local extrasSaveConfig: any

extrasSaveConfig = function(ctx: any)
	local okCall, success = extrasCall(ctx, "saveConfig")
	if not okCall then
		local api: any = ctx.api
		if api and type(api.saveConfig) == "function" then
			local okApi, saved = pcall(api.saveConfig)
			okCall = true
			success = okApi and saved == true
		end
	end
	if not okCall then
		extrasFinish(ctx, false, "Config save is unavailable in this build.", PAL.Ember)
		return
	end
	local ok: any = success == true
	extrasFinish(ctx, ok, ok and "Config saved to disk." or "Config save failed.", ok and PAL.Success or PAL.Ember)
end

local extrasResetConfig: any

extrasResetConfig = function(ctx: any)
	local okCall, success = extrasCall(ctx, "resetPreferences")
	if not okCall then
		local api: any = ctx.api
		if api and type(api.resetConfig) == "function" then
			local okApi, done = pcall(api.resetConfig)
			okCall = true
			success = okApi and done == true
		end
	end
	if not okCall then
		extrasFinish(ctx, false, "Config reset is unavailable in this build.", PAL.Ember)
		return
	end
	local ok: any = success == true
	extrasFinish(ctx, ok, ok and "Extras preferences reset to defaults." or "Config reset failed.", ok and PAL.Success or PAL.Ember)
end

local extrasSyncFlag: any

extrasSyncFlag = function(config: any, field: string, result: any)
	if result == nil then
		return
	end
	if type(config.Extras) ~= "table" then
		config.Extras = {}
	end
	config.Extras[field] = result == true
end

local buildSettings: any

buildSettings = function(ctx: any, page: any)
	local config: any = ctx.config
	pageHeader(ctx, page, "06", "SETTINGS", "INPUTS AND INTERFACE", "settings")

	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 11), Size = UDim2.fromOffset(170, 12), Font = FONT_BOLD, Text = "BUILD VERSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 25), Size = UDim2.fromOffset(170, 24), Font = FONT_HEAD, Text = "v" .. SSF.Version, TextColor3 = PAL.AccentSoft, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local keysCard: any = makePanel(ctx, page, 24, 82, 640, 152, { radius = 8 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "KEYBINDS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	local keybindHint: any = makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(236, 12), Size = UDim2.fromOffset(388, 12), Font = FONT_BOLD, Text = "NO KEYBIND CONFLICTS - CLICK A KEYCAP, THEN PRESS A KEY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(keysCard, 16, 36, 608)
	addRefresher(ctx, function()
		local hintText, hintColor = extrasKeybindHint(ctx)
		keybindHint.Text = hintText
		keybindHint.TextColor3 = hintColor
	end)

	local keybindDefs: any = {
		{ target = "Toggle", title = "TOGGLE ENGINE", desc = "Arm or disarm the fight brain and auto block.", active = function()
			return config.Fights.Enabled == true
		end },
		{ target = "Gui", title = "SHOW / HIDE GUI", desc = "Hide the panel to the S&S chip and bring it back.", active = function()
			return false
		end },
		{ target = "AutoBlock", title = "AUTO BLOCK", desc = "Toggle only the humanized auto block.", active = function()
			return config.AutoBlock.Enabled == true
		end },
	}
	for index, item in ipairs(keybindDefs) do
		local target: string = item.target
		local rowY: any = 46 + (index - 1) * 36
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 2), Size = UDim2.fromOffset(330, 14), Font = FONT_BOLD, Text = item.title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 5 })
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 17), Size = UDim2.fromOffset(360, 12), Font = FONT_BODY, Text = item.desc, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 5 })
		local captureHint: any = makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(380, rowY + 11), Size = UDim2.fromOffset(104, 10), Font = FONT_BOLD, Text = "PRESS A KEY", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, Visible = false, ZIndex = 5 })
		makeKeybindButton(ctx, keysCard, 494, rowY, 130, 32, {
			fontSize = 15,
			getText = function(): string
				return keyLabel(config.Keys[target])
			end,
			getState = function(): string
				if ctx.captureTarget == target then
					return "capturing"
				end
				if item.active() then
					return "active"
				end
				return "idle"
			end,
			onClick = function()
				toggleCapture(ctx, target)
			end,
		})
		addRefresher(ctx, function()
			captureHint.Visible = ctx.captureTarget == target
		end)
	end

	local interfaceCard: any = makePanel(ctx, page, 24, 242, 312, 130, { radius = 8 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "INTERFACE", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(interfaceCard, 14, 34, 284)
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 40), Size = UDim2.fromOffset(180, 13), Font = FONT_BOLD, Text = "STATUS HUD OVERLAY", TextColor3 = PAL.Text, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 53), Size = UDim2.fromOffset(190, 12), Font = FONT_BODY, Text = "Live status and ping while playing.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local hudStateLabel: any = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(202, 45), Size = UDim2.fromOffset(38, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local hudSwitch: any = makeSwitch(ctx, interfaceCard, 252, 40, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = false,
		onChanged = function(on: boolean)
			if ctx.setHud then
				ctx.setHud(on)
			end
		end,
	})
	addDivider(interfaceCard, 14, 66, 284)
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 72), Size = UDim2.fromOffset(180, 13), Font = FONT_BOLD, Text = "BACKGROUND DOT MATRIX", TextColor3 = PAL.Text, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 85), Size = UDim2.fromOffset(190, 12), Font = FONT_BODY, Text = "Animated grid, glow and energy bolts.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local dotsStateLabel: any = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(202, 77), Size = UDim2.fromOffset(38, 12), Font = FONT_BOLD, Text = "ON", TextColor3 = PAL.Success, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local dotsSwitch: any = makeSwitch(ctx, interfaceCard, 252, 72, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = true,
		onChanged = function(on: boolean)
			if ctx.setDots then
				ctx.setDots(on)
			end
		end,
	})
	local interfaceHint: any = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 104), Size = UDim2.fromOffset(284, 20), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	addRefresher(ctx, function()
		local hudOn: any = ctx.options.hud == true
		hudSwitch.set(hudOn, false)
		hudStateLabel.Text = hudOn and "ON" or "OFF"
		hudStateLabel.TextColor3 = hudOn and PAL.Success or PAL.Muted
		local dotsOn: any = ctx.options.dots ~= false
		dotsSwitch.set(dotsOn, false)
		dotsStateLabel.Text = dotsOn and "ON" or "OFF"
		dotsStateLabel.TextColor3 = dotsOn and PAL.Success or PAL.Muted
		interfaceHint.Text = "GUI key: " .. keyLabel(config.Keys.Gui) .. ". Hidden panel leaves the S&S chip on screen."
	end)

	local licenseCard: any = makePanel(ctx, page, 344, 242, 320, 130, { radius = 8 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "LICENSE AND CREDITS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(licenseCard, 14, 34, 292)
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 43), Size = UDim2.fromOffset(292, 14), Font = FONT_BOLD, Text = "Auto Block: Original work by Ayer (@aristooey)", TextColor3 = PAL.AccentSoft, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 60), Size = UDim2.fromOffset(292, 32), Font = FONT_BODY, Text = "M1AutoBlock is used under the MIT License with Attribution Requirement. Source: gitlab.com/aristooey/open-source", TextColor3 = PAL.Muted, TextSize = 8, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	addDivider(licenseCard, 14, 94, 292)
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 100), Size = UDim2.fromOffset(292, 12), Font = FONT_BODY, Text = "SigmaAndSkibidi Fights - new build v" .. SSF.Version, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 113), Size = UDim2.fromOffset(292, 12), Font = FONT_BODY, Text = "Includes profiles, brain sharing, combos, adaptation, recovery and replay tools.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local sessionCard: any = makePanel(ctx, page, 24, 380, 640, 130, { radius = 8 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "04", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(260, 22), Font = FONT_HEAD, Text = "SESSION AND DATA", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 11), Font = FONT_BOLD, Text = "SAVED BRAIN DATA STAYS ON DISK", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(sessionCard, 16, 36, 608)
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(430, 36), Font = FONT_BODY, Text = "Save writes the learning state to SigmaAndSkibidiFights/brain_v2.json when file access is available. Unload stops every module, releases inputs and removes the GUI.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	makeActionButton(ctx, sessionCard, 16, 88, 132, 34, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 9 })
	local unloadButton: any = makeActionButton(ctx, sessionCard, 160, 88, 152, 34, "UNLOAD SCRIPT", "danger", function()
		local now: any = os.clock()
		if now < (ctx.unloadArmedUntil or 0) then
			ctx.unloadArmedUntil = 0
			if type(ctx.api.unload) == "function" then
				local okCall: any = pcall(ctx.api.unload)
				if not okCall then
					notify(ctx, "Unload failed.", PAL.Ember)
				end
			end
		else
			ctx.unloadArmedUntil = now + 2.5
			notify(ctx, "Click UNLOAD SCRIPT again to confirm.", PAL.Ember)
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end, { fontSize = 10 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(336, 96), Size = UDim2.fromOffset(288, 14), Font = FONT_BODY, Text = "Re-running the script replaces this build cleanly.", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addRefresher(ctx, function()
		if os.clock() < (ctx.unloadArmedUntil or 0) then
			unloadButton.setText("CONFIRM UNLOAD")
		else
			unloadButton.setText("UNLOAD SCRIPT")
		end
	end)

	makeLabel({ Parent = page, Position = UDim2.fromOffset(24, 516), Size = UDim2.fromOffset(640, 14), Font = FONT_BODY, Text = "SigmaAndSkibidi Fights v" .. SSF.Version .. "  -  Auto Block: Original work by Ayer (@aristooey)", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5 })
end

local extrasClockText: any

extrasClockText = function(timestamp: any): string
	local n: any = tonumber(timestamp) or 0
	if n <= 0 then
		return "never"
	end
	local ok, text = pcall(function()
		return os.date("%H:%M:%S", n)
	end)
	if ok and type(text) == "string" and text ~= "" then
		return text
	end
	return "saved"
end

local extrasPaintOnOff: any

extrasPaintOnOff = function(label: any, on: boolean)
	label.Text = on and "ON" or "OFF"
	label.TextColor3 = on and PAL.Success or PAL.Muted
end

local refreshExtrasProfile: any

refreshExtrasProfile = function(ctx: any, config: any, refs: any)
	local info: any = extrasRead(ctx, "getConfigInfo")
	if info == nil then
		refs.badge.Text = "OFFLINE"
		refs.badge.TextColor3 = PAL.Dim
		refs.info.Text = "Config info is unavailable in this build."
		return
	end
	local profile: any = tostring(info.profile or "custom")
	if type(config.Extras) ~= "table" then
		config.Extras = {}
	end
	config.Extras.ActiveProfile = profile
	local label: any = info.profileLabel
	if type(label) ~= "string" then
		local okLabel, fromModule = extrasCall(ctx, "profileLabel", profile)
		label = okLabel and type(fromModule) == "string" and fromModule or (profile == "custom" and "CUSTOM" or string.upper(profile))
	end
	refs.badge.Text = string.upper(tostring(label))
	refs.badge.TextColor3 = PAL.AccentSoft
	refs.info.Text = string.format(
		"CONFIG %s | FILE %s | AUTO %s\nPROFILE %s | SAVED %s | %s",
		info.loaded and "LOADED" or "DEFAULT",
		info.available and "READY" or "UNAVAILABLE",
		info.autoPersist and "ON" or "OFF",
		string.upper(label),
		extrasClockText(info.savedAt),
		tostring(info.path or "config_v1.json")
	)
end

local refreshExtrasShare: any

refreshExtrasShare = function(ctx: any, refs: any)
	local share: any = extrasRead(ctx, "getShareInfo")
	if share == nil then
		refs.hint.Text = "Brain sharing module unavailable in this build."
		refs.hint.TextColor3 = PAL.Dim
		refs.info.Text = "SHARE FILE: --"
		return
	end
	local action: any = tostring(share.action or "")
	local message: any = tostring(share.message or "")
	if action ~= "" and message ~= "" then
		refs.hint.Text = "LAST " .. string.upper(action) .. ": " .. message
		refs.hint.TextColor3 = PAL.AccentSoft
	else
		refs.hint.Text = "Export or import brain policies through file or clipboard JSON."
		refs.hint.TextColor3 = PAL.Dim
	end
	refs.info.Text = string.format(
		"SHARE FILE: %s\nLAST ACTION: %s | %s",
		tostring(share.path or "brain_shared_v1.json"),
		action ~= "" and string.upper(action) or "NONE",
		extrasClockText(share.at)
	)
end

local refreshExtrasPractice: any

refreshExtrasPractice = function(ctx: any, refs: any)
	local stats: any = extrasRead(ctx, "getPracticeStats")
	if stats == nil then
		refs.switch.set(false, false)
		refs.state.Text = "N/A"
		refs.state.TextColor3 = PAL.Dim
		refs.badge.Text = "UNAVAILABLE"
		refs.badge.TextColor3 = PAL.Dim
		refs.target.Text = "TARGET  --"
		refs.info.Text = "Combo practice module unavailable in this build."
		return
	end
	local enabled: any = stats.enabled == true
	refs.switch.set(enabled, false)
	extrasPaintOnOff(refs.state, enabled)
	extrasPaintOnOff(refs.badge, enabled)
	refs.target.Text = string.format("TARGET  %s  (%d)", string.upper(tostring(stats.label or stats.targetId or "--")), math.floor(tonumber(stats.targetCount) or 0))
	local rate: any = tonumber(stats.rate) or 0
	local last: any = string.upper(tostring(stats.lastResult or "idle"))
	local dealt: any = tonumber(stats.lastDealt) or 0
	if dealt > 0 then
		last = last .. " " .. formatCount(dealt)
	end
	refs.info.Text = string.format(
		"REPS %d | LANDED %d | RATE %s | LAST %s",
		math.floor(tonumber(stats.reps) or 0),
		math.floor(tonumber(stats.landed) or 0),
		formatPct(rate),
		last
	)
end

local refreshExtrasAdapt: any

refreshExtrasAdapt = function(ctx: any, refs: any)
	local stats: any = extrasRead(ctx, "getAdaptStats")
	if stats == nil then
		refs.switch.set(false, false)
		refs.state.Text = "N/A"
		refs.state.TextColor3 = PAL.Dim
		refs.badge.Text = "UNAVAILABLE"
		refs.badge.TextColor3 = PAL.Dim
		refs.strength.Text = "STRENGTH --"
		refs.line1.Text = "Adaptation module unavailable in this build."
		refs.line2.Text = ""
		return
	end
	local enabled: any = stats.enabled == true
	local tracked: any = math.floor(tonumber(stats.tracked) or 0)
	local samples: any = math.floor(tonumber(stats.samples) or 0)
	refs.switch.set(enabled, false)
	extrasPaintOnOff(refs.state, enabled)
	refs.badge.Text = string.format("%d PROFILES", tracked)
	refs.badge.TextColor3 = tracked > 0 and PAL.AccentSoft or PAL.Dim
	refs.strength.Text = string.format("STRENGTH %s", formatPct(tonumber(stats.strength) or 0.18))
	refs.line1.Text = string.format("TRACKED %d | SAMPLES %d | TAG %s", tracked, samples, string.upper(tostring(stats.currentTag or "neutral")))
	local currentName: any = tostring(stats.currentName or "none")
	refs.line2.Text = "NAME " .. truncate(string.upper(currentName), 24)
	refs.line2.TextColor3 = currentName ~= "none" and PAL.Text or PAL.Dim
end

local refreshExtrasRecover: any

refreshExtrasRecover = function(ctx: any, refs: any)
	local stats: any = extrasRead(ctx, "getRecoveryStats")
	if stats == nil then
		refs.autoSwitch.set(false, false)
		refs.rejoinSwitch.set(false, false)
		refs.wakeSwitch.set(false, false)
		extrasPaintOnOff(refs.autoState, false)
		extrasPaintOnOff(refs.rejoinState, false)
		extrasPaintOnOff(refs.wakeState, false)
		refs.badge.Text = "UNAVAILABLE"
		refs.badge.TextColor3 = PAL.Dim
		refs.info.Text = "Recovery module unavailable in this build."
		return
	end
	local autoRecover: any = stats.autoRecover == true
	local rejoin: any = stats.rejoin == true
	local autoWake: any = stats.autoWake == true
	refs.autoSwitch.set(autoRecover, false)
	refs.rejoinSwitch.set(rejoin, false)
	refs.wakeSwitch.set(autoWake, false)
	extrasPaintOnOff(refs.autoState, autoRecover)
	extrasPaintOnOff(refs.rejoinState, rejoin)
	extrasPaintOnOff(refs.wakeState, autoWake)
	local status: any = string.upper(tostring(stats.status or "idle"))
	refs.badge.Text = status
	refs.badge.TextColor3 = status == "IDLE" and PAL.Dim or PAL.AccentSoft
	refs.info.Text = string.format(
		"DEATHS %d | RECOVERIES %d | WAKES %d\nREJOIN ATTEMPTS %d | DELAY %.1fs | WAKE %.2fs",
		math.floor(tonumber(stats.deaths) or 0),
		math.floor(tonumber(stats.recoveries) or 0),
		math.floor(tonumber(stats.wakes) or 0),
		math.floor(tonumber(stats.rejoinAttempts) or 0),
		tonumber(stats.recoverDelay) or 2.5,
		tonumber(stats.wakeInterval) or 0.55
	)
end

local refreshExtrasReplay: any

refreshExtrasReplay = function(ctx: any, config: any, refs: any)
	local recStats: any = {}
	local api: any = ctx.api
	if api and api.recorder and type(api.recorder.getStats) == "function" then
		local okRec, result = pcall(api.recorder.getStats)
		if okRec and type(result) == "table" then
			recStats = result
		end
	end
	local recorderOn: any = config.Recorder ~= nil and config.Recorder.Enabled == true
	local recordingNow: any = recStats.recording == true
	local state: any = recorderOn and (recordingNow and "REC" or "PAUSED") or "OFF"
	refs.badge.Text = state
	refs.badge.TextColor3 = recorderOn and (recordingNow and PAL.Success or PAL.AccentSoft) or PAL.Muted
	local exportInfo: any = extrasRead(ctx, "getExportInfo")
	local lastAction: any = "NONE"
	local lastMessage: any = ""
	local replayPath: any = "replay_v1.json"
	if exportInfo then
		lastAction = string.upper(tostring(exportInfo.action or "none"))
		lastMessage = tostring(exportInfo.message or "")
		replayPath = tostring(exportInfo.replayPath or replayPath)
	end
	refs.info.Text = string.format(
		"EVENTS %d | PATTERNS %d | SAMPLES %d | TIMINGS %d\nLAST %s | REPLAY %s",
		math.floor(tonumber(recStats.events) or 0),
		math.floor(tonumber(recStats.patterns) or 0),
		math.floor(tonumber(recStats.samples) or 0),
		math.floor(tonumber(recStats.timings) or 0),
		lastAction,
		replayPath
	)
	refs.hint.Text = lastMessage ~= "" and truncate(lastMessage, 70) or "Export replays and telemetry to file or clipboard JSON."
end

local refreshExtrasKeybinds: any

refreshExtrasKeybinds = function(ctx: any, config: any, refs: any)
	local report: any = extrasKeybindReport(ctx)
	if report == nil then
		refs.summary.Text = "KEYBIND REPORT UNAVAILABLE"
		refs.summary.TextColor3 = PAL.Dim
		refs.body.Text = "Keybind conflict tools are unavailable in this build."
		refs.body.TextColor3 = PAL.Dim
		refs.tip.Text = "GUARD --"
		return
	end
	local valid: any = report.valid == true
	local conflicts: any = type(report.conflicts) == "table" and #report.conflicts or 0
	local invalid: any = type(report.invalid) == "table" and #report.invalid or 0
	local summary: any = tostring(report.summary or (valid and "Keybinds clear." or "Keybind conflict detected."))
	refs.summary.Text = truncate(string.upper(summary), 84)
	refs.summary.TextColor3 = valid and PAL.Success or PAL.AccentSoft
	refs.body.TextColor3 = valid and PAL.Dim or PAL.AccentSoft
	local bindings: any = type(report.bindings) == "table" and report.bindings or {}
	local keys: any = config.Keys or {}
	refs.body.Text = string.format(
		"VALID %s | CONFLICTS %d | INVALID %d\nTOGGLE %s | GUI %s | AUTO BLOCK %s",
		valid and "YES" or "NO",
		conflicts,
		invalid,
		keyLabel(bindings.Toggle or keys.Toggle),
		keyLabel(bindings.Gui or keys.Gui),
		keyLabel(bindings.AutoBlock or keys.AutoBlock)
	)
	local guardOn: any = type(config.Extras) == "table" and config.Extras.KeybindGuard ~= false
	refs.tip.Text = guardOn and "GUARD ACTIVE" or "GUARD OFF"
	refs.tip.TextColor3 = guardOn and PAL.Success or PAL.Dim
end

local makeExtrasCard: any

makeExtrasCard = function(ctx: any, page: Instance, x: number, y: number, w: number, h: number, index: string, title: string, tinted: boolean?): any
	local card: any = makePanel(ctx, page, x, y, w, h, { radius = 8, tinted = tinted == true })
	local left: any = 12
	if tinted == true then
		addRail(card, h)
		left = 14
	end
	makeLabel({ Parent = card, Position = UDim2.fromOffset(left, 8), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = index, TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = card, Position = UDim2.fromOffset(left + 22, 6), Size = UDim2.fromOffset(w - left - 110, 20), Font = FONT_HEAD, Text = title, TextColor3 = PAL.Text, TextSize = 15, ZIndex = 5 })
	addDivider(card, left, 28, w - left * 2)
	return card
end

local makeExtrasBadge: any

makeExtrasBadge = function(card: any, w: number, text: string, color: Color3?): any
	return makeLabel({ Parent = card, Position = UDim2.fromOffset(w - 118, 11), Size = UDim2.fromOffset(104, 11), Font = FONT_BOLD, Text = text, TextColor3 = color or PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
end

local buildExtrasProfile: any

buildExtrasProfile = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 24, 78, 314, 128, "01", "PROFILE & CONFIG", true)
	local badge: any = makeExtrasBadge(card, 314, "CUSTOM")
	local profiles: any = extrasRead(ctx, "getProfiles")
	local presets: any = {}
	if type(profiles) == "table" then
		for index = 1, math.min(#profiles, 5) do
			local item: any = profiles[index]
			if type(item) == "table" and type(item.id) == "string" then
				presets[#presets + 1] = { id = item.id, label = tostring(item.label or item.id) }
			end
		end
	end
	if #presets == 0 then
		presets = {
			{ id = "balanced", label = "BALANCED" },
			{ id = "rush", label = "RUSH" },
			{ id = "turtle", label = "TURTLE" },
			{ id = "techlab", label = "TECH LAB" },
			{ id = "chaos", label = "CHAOS" },
		}
	end
	for index, item in ipairs(presets) do
		local id: string = item.id
		local label: string = item.label
		makeChoiceChip(ctx, card, 14 + (index - 1) * 48, 36, 45, 20, label, function(): boolean
			return type(config.Extras) == "table" and config.Extras.ActiveProfile == id
		end, function()
			extrasApplyProfile(ctx, id, label)
		end, 8)
	end
	makeChoiceChip(ctx, card, 254, 36, 45, 20, "CUSTOM", function(): boolean
		return type(config.Extras) ~= "table" or config.Extras.ActiveProfile == nil or config.Extras.ActiveProfile == "custom"
	end, function()
		notify(ctx, "CUSTOM profile edits stay live in this panel.", PAL.AccentSoft)
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, 8)
	makeActionButton(ctx, card, 14, 62, 138, 24, "SAVE CONFIG", "accent", function()
		extrasSaveConfig(ctx)
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 160, 62, 140, 24, "RESET CONFIG", "danger", function()
		extrasResetConfig(ctx)
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 90), Size = UDim2.fromOffset(286, 34), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	local refs: any = { badge = badge, info = info }
	addRefresher(ctx, function()
		refreshExtrasProfile(ctx, config, refs)
	end)
end

local buildExtrasSharing: any

buildExtrasSharing = function(ctx: any, page: any)
	local card: any = makeExtrasCard(ctx, page, 350, 78, 314, 128, "02", "BRAIN SHARING", false)
	makeExtrasBadge(card, 314, "FILE + CLIPBOARD")
	local hint: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 34), Size = UDim2.fromOffset(286, 26), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	makeActionButton(ctx, card, 14, 64, 74, 24, "EXPORT", "accent", function()
		extrasInvoke(ctx, "exportBrain", "Brain export")
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 94, 64, 100, 24, "IMPORT MERGE", "default", function()
		extrasInvoke(ctx, "importBrain", "Brain import", "merge")
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 200, 64, 100, 24, "IMPORT REPLACE", "danger", function()
		extrasInvoke(ctx, "importBrain", "Brain import", "replace")
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 93), Size = UDim2.fromOffset(286, 30), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	local refs: any = { hint = hint, info = info }
	addRefresher(ctx, function()
		refreshExtrasShare(ctx, refs)
	end)
end

local buildExtrasPractice: any

buildExtrasPractice = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 24, 214, 314, 108, "03", "COMBO PRACTICE", true)
	local badge: any = makeExtrasBadge(card, 314, "OFF")
	local sw: any = makeSwitch(ctx, card, 14, 38, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = type(config.Extras) == "table" and config.Extras.ComboPractice == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setPracticeEnabled", on)
			if not okCall then
				extrasFinish(ctx, false, "Combo practice is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "ComboPractice", result)
			extrasFinish(ctx, result == true, result == true and "Combo practice ON." or "Combo practice OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local state: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(64, 44), Size = UDim2.fromOffset(34, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local target: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(100, 40), Size = UDim2.fromOffset(200, 18), Font = FONT_HEAD, Text = "TARGET  --", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeActionButton(ctx, card, 14, 64, 138, 22, "CYCLE TARGET", "default", function()
		local okCall, nextId = extrasCall(ctx, "cyclePracticeTarget")
		if not okCall then
			extrasFinish(ctx, false, "Practice targets are unavailable in this build.", PAL.Ember)
			return
		end
		extrasFinish(ctx, true, "Practice target: " .. tostring(nextId or "--") .. ".", PAL.AccentSoft)
	end, { fontSize = 8, radius = 5 })
	makeActionButton(ctx, card, 160, 64, 140, 22, "RESET PRACTICE", "danger", function()
		extrasInvoke(ctx, "resetPractice", "Practice reset")
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 90), Size = UDim2.fromOffset(286, 14), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local refs: any = { switch = sw, state = state, badge = badge, target = target, info = info }
	addRefresher(ctx, function()
		refreshExtrasPractice(ctx, refs)
	end)
end

local buildExtrasAdaptation: any

buildExtrasAdaptation = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 350, 214, 314, 108, "04", "OPPONENT ADAPTATION", false)
	local badge: any = makeExtrasBadge(card, 314, "0 PROFILES")
	local sw: any = makeSwitch(ctx, card, 14, 38, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = type(config.Extras) == "table" and config.Extras.OpponentAdaptation == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setAdaptationEnabled", on)
			if not okCall then
				extrasFinish(ctx, false, "Opponent adaptation is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "OpponentAdaptation", result)
			extrasFinish(ctx, result == true, result == true and "Opponent adaptation ON." or "Opponent adaptation OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local state: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(64, 44), Size = UDim2.fromOffset(34, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local strength: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(100, 40), Size = UDim2.fromOffset(200, 18), Font = FONT_HEAD, Text = "STRENGTH 18%", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local line1: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 64), Size = UDim2.fromOffset(286, 12), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 8, ZIndex = 5 })
	local line2: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 80), Size = UDim2.fromOffset(200, 14), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 8, ZIndex = 5 })
	makeActionButton(ctx, card, 222, 76, 80, 22, "RESET", "danger", function()
		extrasInvoke(ctx, "resetAdaptation", "Adaptation reset")
	end, { fontSize = 8, radius = 5 })
	local refs: any = { badge = badge, switch = sw, state = state, strength = strength, line1 = line1, line2 = line2 }
	addRefresher(ctx, function()
		refreshExtrasAdapt(ctx, refs)
	end)
end

local buildExtrasRecover: any

buildExtrasRecover = function(ctx: any, page: any)
	local config: any = ctx.config
	local extrasCfg: any = type(config.Extras) == "table" and config.Extras or {}
	local card: any = makeExtrasCard(ctx, page, 24, 330, 314, 108, "05", "RECOVER & WAKE", true)
	local badge: any = makeExtrasBadge(card, 314, "IDLE")

	makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 33), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "AUTO RECOVER", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	local autoSwitch: any = makeSwitch(ctx, card, 14, 46, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = extrasCfg.AutoRecover == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setAutoRecover", on)
			if not okCall then
				extrasFinish(ctx, false, "Auto recover is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "AutoRecover", result)
			extrasFinish(ctx, result == true, result == true and "Auto recover ON." or "Auto recover OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local autoState: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(64, 51), Size = UDim2.fromOffset(36, 12), Font = FONT_BOLD, Text = extrasCfg.AutoRecover == true and "ON" or "OFF", TextColor3 = extrasCfg.AutoRecover == true and PAL.Success or PAL.Muted, TextSize = 8, ZIndex = 5 })

	makeLabel({ Parent = card, Position = UDim2.fromOffset(112, 33), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "REJOIN", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	local rejoinSwitch: any = makeSwitch(ctx, card, 112, 46, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = extrasCfg.RecoverRejoin == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setRecoverRejoin", on)
			if not okCall then
				extrasFinish(ctx, false, "Rejoin is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "RecoverRejoin", result)
			extrasFinish(ctx, result == true, result == true and "Rejoin ON." or "Rejoin OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local rejoinState: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(162, 51), Size = UDim2.fromOffset(36, 12), Font = FONT_BOLD, Text = extrasCfg.RecoverRejoin == true and "ON" or "OFF", TextColor3 = extrasCfg.RecoverRejoin == true and PAL.Success or PAL.Muted, TextSize = 8, ZIndex = 5 })

	makeLabel({ Parent = card, Position = UDim2.fromOffset(210, 33), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "AUTO WAKE", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	local wakeSwitch: any = makeSwitch(ctx, card, 210, 46, {
		w = 44,
		h = 22,
		knob = 16,
		offX = 3,
		onX = 25,
		on = extrasCfg.AutoWake == true,
		onChanged = function(on: boolean)
			local okCall, result = extrasCall(ctx, "setAutoWake", on)
			if not okCall then
				extrasFinish(ctx, false, "Auto wake is unavailable in this build.", PAL.Ember)
				return
			end
			extrasSyncFlag(config, "AutoWake", result)
			extrasFinish(ctx, result == true, result == true and "Auto wake ON." or "Auto wake OFF.", result == true and PAL.Success or PAL.Muted)
		end,
	})
	local wakeState: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(260, 51), Size = UDim2.fromOffset(36, 12), Font = FONT_BOLD, Text = extrasCfg.AutoWake == true and "ON" or "OFF", TextColor3 = extrasCfg.AutoWake == true and PAL.Success or PAL.Muted, TextSize = 8, ZIndex = 5 })

	makeActionButton(ctx, card, 14, 78, 102, 22, "WAKE NOW", "accent", function()
		local okCall, woke = extrasCall(ctx, "wakeNow")
		if not okCall then
			extrasFinish(ctx, false, "Wake input is unavailable in this build.", PAL.Ember)
			return
		end
		local ok: any = woke == true
		extrasFinish(ctx, ok, ok and "Wake input sent." or "Wake input could not be sent.", ok and PAL.Success or PAL.Ember)
	end, { fontSize = 8, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(124, 73), Size = UDim2.fromOffset(176, 28), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 7, TextWrapped = true, ZIndex = 5 })
	local refs: any = {
		badge = badge,
		autoSwitch = autoSwitch,
		rejoinSwitch = rejoinSwitch,
		wakeSwitch = wakeSwitch,
		autoState = autoState,
		rejoinState = rejoinState,
		wakeState = wakeState,
		info = info,
	}
	addRefresher(ctx, function()
		refreshExtrasRecover(ctx, refs)
	end)
end

local buildExtrasReplay: any

buildExtrasReplay = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 350, 330, 314, 108, "06", "REPLAY & TELEMETRY", false)
	local badge: any = makeExtrasBadge(card, 314, "OFF")
	makeActionButton(ctx, card, 14, 36, 88, 23, "EXPORT REPLAY", "accent", function()
		extrasInvoke(ctx, "exportReplay", "Replay export")
	end, { fontSize = 7, radius = 5 })
	makeActionButton(ctx, card, 108, 36, 90, 23, "IMPORT REPLAY", "default", function()
		extrasInvoke(ctx, "importReplay", "Replay import")
	end, { fontSize = 7, radius = 5 })
	makeActionButton(ctx, card, 204, 36, 96, 23, "EXPORT TELEMETRY", "accent", function()
		extrasInvoke(ctx, "exportTelemetry", "Telemetry export")
	end, { fontSize = 7, radius = 5 })
	local info: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 63), Size = UDim2.fromOffset(286, 26), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Muted, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	local hint: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(14, 92), Size = UDim2.fromOffset(286, 12), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	local refs: any = { badge = badge, info = info, hint = hint }
	addRefresher(ctx, function()
		refreshExtrasReplay(ctx, config, refs)
	end)
end

local buildExtrasKeybinds: any

buildExtrasKeybinds = function(ctx: any, page: any)
	local config: any = ctx.config
	local card: any = makeExtrasCard(ctx, page, 24, 446, 640, 88, "07", "KEYBIND CONFLICT", true)
	local summary: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(250, 11), Size = UDim2.fromOffset(374, 12), Font = FONT_BOLD, Text = "KEYBINDS CLEAR", TextColor3 = PAL.Success, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local body: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(440, 38), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	makeActionButton(ctx, card, 472, 30, 152, 32, "FIX CONFLICTS", "accent", function()
		local okCall, count, message = extrasCall(ctx, "fixKeybindConflicts")
		if not okCall then
			extrasFinish(ctx, false, "Keybind fixer is unavailable in this build.", PAL.Ember)
			return
		end
		local fixed: any = tonumber(count) or 0
		local text: any = type(message) == "string" and message or (fixed > 0 and "Keybind conflicts fixed." or "Keybinds already clear.")
		extrasFinish(ctx, fixed > 0, text, fixed > 0 and PAL.Success or PAL.Dim)
	end, { fontSize = 9, radius = 6 })
	local tip: any = makeLabel({ Parent = card, Position = UDim2.fromOffset(472, 66), Size = UDim2.fromOffset(152, 10), Font = FONT_BOLD, Text = "GUARD ACTIVE", TextColor3 = PAL.Success, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local refs: any = { summary = summary, body = body, tip = tip }
	addRefresher(ctx, function()
		refreshExtrasKeybinds(ctx, config, refs)
	end)
end

local buildExtras: any

buildExtras = function(ctx: any, page: any)
	pageHeader(ctx, page, "05", "EXTRAS", "TOOLS AND WATCHERS", "extras")
	buildExtrasProfile(ctx, page)
	buildExtrasSharing(ctx, page)
	buildExtrasPractice(ctx, page)
	buildExtrasAdaptation(ctx, page)
	buildExtrasRecover(ctx, page)
	buildExtrasReplay(ctx, page)
	buildExtrasKeybinds(ctx, page)
end

local makeNav: any

makeNav = function(ctx: any, sidebar: Instance, def: any, y: number): any
	local active: any = false
	local hover: any = false
	local button: any = makeButton({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(204, 38),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 1,
		ZIndex = 5,
	})
	rounded(button, 8)
	local buttonStroke: any = stroke(button, PAL.Stroke, 1, 1)
	local icon: any = new("Frame", {
		Name = "Icon",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 6),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 6,
	}, button)
	rounded(icon, 6)
	local iconStroke: any = stroke(icon, PAL.StrokeSoft, 1)
	local vector: any = makeVectorIcon(icon, 18, def.id, 7, PAL.Muted)
	vector.root.Position = UDim2.fromOffset(4, 4)
	local label: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(48, 3),
		Size = UDim2.fromOffset(122, 18),
		Font = FONT_HEAD,
		Text = def.label,
		TextColor3 = PAL.Muted,
		TextSize = 14,
		ZIndex = 6,
	})
	local subLabel: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(49, 20),
		Size = UDim2.fromOffset(122, 10),
		Font = FONT_BOLD,
		Text = def.sub,
		TextColor3 = PAL.Dim,
		TextSize = 7,
		ZIndex = 6,
	})
	local indexLabel: any = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(174, 13),
		Size = UDim2.fromOffset(18, 12),
		Font = FONT_HEAD,
		Text = def.index,
		TextColor3 = PAL.Dim,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
	})
	attachPress(ctx, button)

	local apply: any

	apply = function()
		local bg: any = PAL.SurfaceHi
		local bgT: any = 1
		local stC: any = PAL.Stroke
		local stT: any = 1
		local ibg: any = PAL.SurfaceHi
		local istC: any = PAL.StrokeSoft
		local iTxt: any = PAL.Muted
		local lTxt: any = PAL.Muted
		local sTxt: any = PAL.Dim
		local nTxt: any = PAL.Dim
		if active then
			bg = Color3.fromRGB(62, 18, 28)
			bgT = 0
			stC = PAL.Accent
			stT = 0
			ibg = PAL.AccentTint
			istC = PAL.AccentDeep
			iTxt = PAL.AccentSoft
			lTxt = PAL.Text
			sTxt = PAL.AccentSoft
			nTxt = PAL.AccentSoft
		elseif hover then
			bg = PAL.SurfaceHi
			bgT = 0.25
			stC = PAL.Stroke
			stT = 0.4
			ibg = PAL.SurfaceHi
			istC = PAL.Stroke
			iTxt = PAL.AccentSoft
			lTxt = PAL.Text
		end
		TweenService:Create(button, TWEEN_NAV, { BackgroundColor3 = bg, BackgroundTransparency = bgT }):Play()
		TweenService:Create(buttonStroke, TWEEN_NAV, { Color = stC, Transparency = stT }):Play()
		TweenService:Create(icon, TWEEN_NAV, { BackgroundColor3 = ibg }):Play()
		TweenService:Create(iconStroke, TWEEN_NAV, { Color = istC }):Play()
		vector.setColor(iTxt)
		label.TextColor3 = lTxt
		subLabel.TextColor3 = sTxt
		indexLabel.TextColor3 = nTxt
	end

	track(ctx, button.MouseEnter, function()
		hover = true
		if not active then
			apply()
		end
	end)
	track(ctx, button.MouseLeave, function()
		hover = false
		if not active then
			apply()
		end
	end)
	track(ctx, button.Activated, function()
		if ctx.showPage then
			ctx.showPage(def.id)
		end
	end)
	apply()

	return {
		id = def.id,
		button = button,
		setActive = function(value: boolean)
			local nextActive: any = value == true
			if nextActive == active then
				return
			end
			active = nextActive
			hover = false
			apply()
		end,
	}
end

local updateHud: any

updateHud = function(ctx: any)
	local hudGui: any = ctx.hudGui
	if not hudGui then
		return
	end
	local hudOn: any = ctx.options.hud == true
	hudGui.Enabled = hudOn
	if not hudOn then
		return
	end
	local config: any = ctx.config
	local fightOn: any = config.Fights.Enabled == true
	local blockOn: any = config.AutoBlock.Enabled == true
	local trainingOn: any = config.Brain.Training == true
	local status: any = "STANDBY"
	if fightOn then
		status = trainingOn and "TRAINING" or "ARMED"
	elseif blockOn then
		status = "BLOCK ONLY"
	end
	local ms: any = pingMilliseconds()
	local pingStr: any = pingText(ms)
	if ctx.hudLabel then
		ctx.hudLabel.Text = string.format("<font color=\"#ff3b4b\">*</font>  %s  <font color=\"#ff8288\">|  %s</font>", status, pingStr)
	end
	if ctx.hudShadow then
		ctx.hudShadow.Text = "*  " .. status .. "  |  " .. pingStr
	end
end

local buildHud: any

buildHud = function(ctx: any)
	local hudGui: any = new("ScreenGui", {
		Name = "SigmaAndSkibidiFightsHud",
		DisplayOrder = 1000000,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Enabled = false,
	}, PlayerGui)
	ctx.hudGui = hudGui
	ctx.hudShadow = new("TextLabel", {
		Name = "HudShadow",
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BOLD,
		Position = UDim2.new(0.5, 0, 0, 41),
		Size = UDim2.new(0, 0, 0, 28),
		Text = "",
		TextColor3 = Color3.fromRGB(0, 0, 0),
		TextSize = 11,
		TextTransparency = 0.45,
		ZIndex = 1,
	}, hudGui)
	local pill: any = new("Frame", {
		Name = "HudPill",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.new(0.5, 0, 0, 40),
		Size = UDim2.new(0, 0, 0, 28),
		ZIndex = 2,
	}, hudGui)
	rounded(pill, 6)
	local pillStroke: any = stroke(pill, Color3.fromRGB(78, 20, 30), 1)
	paintGradient(pill, Color3.fromRGB(26, 29, 38), PAL.BaseDeep, 90)
	padding(pill, 12, 12, 0, 0)
	new("Frame", {
		Name = "Gloss",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 1, 0, 0),
		Size = UDim2.new(1, -2, 0, 1),
		ZIndex = 5,
	}, pill)
	local label: any = new("TextLabel", {
		Name = "HudLabel",
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Font = FONT_BOLD,
		Position = UDim2.new(0, 0, 0, 0),
		RichText = true,
		Size = UDim2.new(0, 0, 1, 0),
		Text = "",
		TextColor3 = PAL.Text,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 4,
	}, pill)
	ctx.hudLabel = label
	ctx.hudPill = pill
	ctx.hudPillStroke = pillStroke
end

local GRID_DOTS_B64: any = "iVBORw0KGgoAAAANSUhEUgAAABgAAAAYCAYAAADgdz34AAAASUlEQVR42mNgGAWjYBQMLvD//3+m////M5Gih5EEwzkYGBjkodyHjIyMP6jtcvX///+vh2J1Yn3CROtgHRxBREkkj4JRMAroAAAWjCmfvL7IXwAAAABJRU5ErkJggg=="
local B64_CHARS: any = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local b64Values: any = {}
for index = 1, #B64_CHARS do
	b64Values[string.byte(B64_CHARS, index)] = index - 1
end

local decodeBase64: any

decodeBase64 = function(data: any): string
	local pieces: any = {}
	local count: any = 0
	local accumulator: any = 0
	local bits: any = 0
	for index = 1, #data do
		local code: any = string.byte(data, index)
		if code == 61 then
			break
		end
		local value: any = b64Values[code]
		if value then
			accumulator = accumulator * 64 + value
			bits = bits + 6
			while bits >= 8 do
				bits = bits - 8
				local divisor: any = 2 ^ bits
				count = count + 1
				pieces[count] = string.char(math.floor(accumulator / divisor) % 256)
				accumulator = accumulator % divisor
			end
		end
	end
	return table.concat(pieces)
end

local loadEmbeddedAsset: any

loadEmbeddedAsset = function(key: any, filename: any, encoded: any): any
	if type(encoded) ~= "string" or #encoded == 0 then
		return nil
	end
	local cache: any = getgenv().sigmaandskibidi_assets
	if type(cache) ~= "table" then
		cache = {}
		getgenv().sigmaandskibidi_assets = cache
	end
	if type(cache[key]) == "string" and #cache[key] > 0 then
		return cache[key]
	end
	if type(writefile) ~= "function" or type(getcustomasset) ~= "function" then
		return nil
	end
	local exists: any = false
	if type(isfile) == "function" then
		local ok, result = pcall(function()
			return isfile(filename)
		end)
		exists = ok and result == true
	end
	if not exists then
		local decoded: any = decodeBase64(encoded)
		if #decoded == 0 then
			return nil
		end
		local ok: any = pcall(function()
			writefile(filename, decoded)
		end)
		if not ok then
			return nil
		end
	end
	local ok, uri = pcall(function()
		return getcustomasset(filename)
	end)
	if ok and type(uri) == "string" and #uri > 0 then
		cache[key] = uri
		return uri
	end
	return nil
end

local BG_BOLT_CHAINS: any = {
	{ startX = -18, startY = 72, stepX = 46, stepY = 52, segments = 9, red = true },
	{ startX = 704, startY = 40, stepX = -44, stepY = 49, segments = 9, red = false },
	{ startX = 64, startY = 560, stepX = 58, stepY = -54, segments = 8, red = false },
}

local buildBolt: any

buildBolt = function(root: Instance, chain: any): any
	local points: any = {}
	local joints: any = {}
	for step = 0, chain.segments do
		local jx: any = chain.startX + chain.stepX * step
		local jy: any = chain.startY + chain.stepY * step
		local zig: any = 0
		if step > 0 and step < chain.segments then
			zig = (step % 2 == 0) and -13 or 13
		end
		local point: any = Vector2.new(jx + zig, jy + zig * 0.55)
		points[#points + 1] = point
		local joint: any = new("Frame", {
			Name = "BoltJoint",
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = chain.red and PAL.AccentSoft or PAL.White,
			BackgroundTransparency = 0.35,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(point.X, point.Y),
			Size = UDim2.fromOffset(4, 4),
			ZIndex = 2,
		}, root)
		rounded(joint, 2)
		joints[#joints + 1] = joint
	end
	local segments: any = {}
	local halos: any = {}
	for step = 1, #points - 1 do
		local a: any = points[step]
		local b: any = points[step + 1]
		local dx: any = b.X - a.X
		local dy: any = b.Y - a.Y
		local length: any = math.sqrt(dx * dx + dy * dy)
		local rotation: any = math.atan2(dy, dx) * 180 / math.pi
		local cx: any = (a.X + b.X) * 0.5
		local cy: any = (a.Y + b.Y) * 0.5
		local halo: any = new("Frame", {
			Name = "BoltHalo",
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = chain.red and PAL.AccentDeep or PAL.AccentDeep,
			BackgroundTransparency = 0.88,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(cx, cy),
			Rotation = rotation,
			Size = UDim2.fromOffset(math.max(8, length), 8),
			ZIndex = 2,
		}, root)
		rounded(halo, 4)
		halos[#halos + 1] = halo
		local seg: any = new("Frame", {
			Name = "BoltSegment",
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = chain.red and PAL.AccentSoft or PAL.Accent,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(cx, cy),
			Rotation = rotation,
			Size = UDim2.fromOffset(math.max(8, length), 2),
			ZIndex = 2,
		}, root)
		rounded(seg, 1)
		segments[#segments + 1] = seg
	end
	return { segments = segments, halos = halos, joints = joints, red = chain.red == true }
end

local buildBackground: any

buildBackground = function(ctx: any, content: Instance)
	local root: any = new("Frame", {
		Name = "BackgroundFx",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, content)
	ctx.bgFxRoot = root

	local glowRoot: any = new("Frame", {
		Name = "AmbientGlow",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	}, root)
	local glows: any = {}
	local addGlow: any
	addGlow = function(x: number, y: number, w: number, h: number, rotation: number, color: Color3, base: number)
		local glow: any = new("Frame", {
			Name = "Glow",
			Active = false,
			BackgroundColor3 = color,
			BackgroundTransparency = base,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(x, y),
			Rotation = rotation,
			Size = UDim2.fromOffset(w, h),
			ZIndex = 1,
		}, glowRoot)
		new("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(0.55, 0.4),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 55,
		}, glow)
		glows[#glows + 1] = { frame = glow, base = base }
	end
	addGlow(430, -130, 320, 260, 18, PAL.Accent, 0.94)
	addGlow(-120, 340, 340, 280, -22, PAL.AccentDeep, 0.9)
	addGlow(250, 160, 280, 230, 35, PAL.Ember, 0.966)
	ctx.bgGlows = glows

	local gridUri: any = loadEmbeddedAsset("ui_grid_dots_png", "sigmaandskibidi_grid_dots.png", GRID_DOTS_B64)
	local gridTile: any = new("ImageLabel", {
		Name = "GridTile",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Image = gridUri or "",
		ScaleType = Enum.ScaleType.Tile,
		TileSize = UDim2.fromOffset(24, 24),
		ImageTransparency = 0.87,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(688, 548),
		ZIndex = 2,
	}, root)
	ctx.bgGrid = gridTile
	if not gridUri then
		for row = 0, 7 do
			for col = 0, 11 do
				local red: any = ((col * 7 + row * 11) % 9) == 0
				local dot: any = new("Frame", {
					Name = "GridDot",
					Active = false,
					BackgroundColor3 = red and PAL.AccentDeep or PAL.Muted,
					BackgroundTransparency = red and 0.5 or 0.86,
					BorderSizePixel = 0,
					Position = UDim2.fromOffset(18 + col * 56, 18 + row * 68),
					Size = UDim2.fromOffset(2, 2),
					ZIndex = 2,
				}, gridTile)
				rounded(dot, 1)
			end
		end
	end

	local boltRoot: any = new("Frame", {
		Name = "EnergyBolts",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 2,
	}, root)
	local bolts: any = {}
	for index = 1, #BG_BOLT_CHAINS do
		bolts[index] = buildBolt(boltRoot, BG_BOLT_CHAINS[index])
	end
	ctx.bgBolts = bolts
	ctx.bgFxRoot.Visible = ctx.options.dots ~= false
end

local computeFitScale: any

computeFitScale = function(ctx: any)
	local size: any = ctx.screenGui.AbsoluteSize
	local vx: any = size.X > 0 and size.X or 1280
	local vy: any = size.Y > 0 and size.Y or 720
	ctx.fitScale = math.clamp(math.min((vx - 16) / 920, (vy - 16) / 600), 0.4, 1)
	return ctx.fitScale
end

local viewportSize: any

viewportSize = function(ctx: any): (number, number)
	local size: any = ctx.screenGui.AbsoluteSize
	local vx: any = size.X > 0 and size.X or 1280
	local vy: any = size.Y > 0 and size.Y or 720
	return vx, vy
end

local clampChipPosition: any

clampChipPosition = function(ctx: any, x: number, y: number): (number, number)
	local vx, vy = viewportSize(ctx)
	local chipW: any = 70
	local chipH: any = 36
	local maxX: any = math.max(8, vx - chipW - 8)
	local maxY: any = math.max(8, vy - chipH - 8)
	return math.clamp(x, 8, maxX), math.clamp(y, 8, maxY)
end

local savedChipPosition: any

savedChipPosition = function(ctx: any): (number, number)
	local saved: any = getgenv().sigmaandskibidifights_restore_pos
	if type(saved) == "table" then
		local sx: any = tonumber(saved.X)
		local sy: any = tonumber(saved.Y)
		if sx and sy then
			return clampChipPosition(ctx, sx, sy)
		end
	end
	return clampChipPosition(ctx, 18, 148)
end

local placeRestoreChip: any

placeRestoreChip = function(ctx: any)
	local x, y = savedChipPosition(ctx)
	ctx.restoreChip.Position = UDim2.fromOffset(x, y)
	ctx.restoreChip.BackgroundTransparency = 0
	ctx.restoreLabel.TextTransparency = 0
	ctx.restoreStroke.Transparency = 0
	ctx.chipScale.Scale = 0.78
	ctx.restoreChip.Visible = true
end

local openWindow: any

openWindow = function(ctx: any)
	if ctx.destroyed or ctx.gui == nil then
		return
	end
	if ctx.gui.visible and not ctx.closing then
		return
	end
	cancelCapture(ctx)
	ctx.closing = false
	ctx.gui.visible = true
	ctx.transitionToken = ctx.transitionToken + 1
	local token: any = ctx.transitionToken
	computeFitScale(ctx)
	ctx.windowScale.Scale = ctx.fitScale * 0.94
	ctx.window.Visible = true
	ctx.shade.Visible = true
	ctx.shade.BackgroundTransparency = 0
	TweenService:Create(ctx.shade, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
	TweenService:Create(ctx.windowScale, TweenInfo.new(0.36, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Scale = ctx.fitScale }):Play()
	if ctx.restoreChip.Visible then
		TweenService:Create(ctx.chipScale, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0.8 }):Play()
		TweenService:Create(ctx.restoreChip, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(ctx.restoreStroke, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
		TweenService:Create(ctx.restoreLabel, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 1 }):Play()
	end
	task.delay(0.34, function()
		if ctx.destroyed or token ~= ctx.transitionToken then
			return
		end
		ctx.shade.Visible = false
		ctx.shade.BackgroundTransparency = 1
		if ctx.restoreChip.Visible then
			ctx.restoreChip.Visible = false
			ctx.chipScale.Scale = 1
			ctx.restoreChip.BackgroundTransparency = 0
			ctx.restoreLabel.TextTransparency = 0
			ctx.restoreStroke.Transparency = 0
		end
	end)
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local closeWindow: any

closeWindow = function(ctx: any)
	if ctx.destroyed or ctx.gui == nil then
		return
	end
	if not ctx.gui.visible or ctx.closing then
		return
	end
	cancelCapture(ctx)
	if ctx.toastLabel then
		ctx.toastLabel.Visible = false
		ctx.toastExpires = 0
	end
	ctx.closing = true
	ctx.gui.visible = false
	ctx.transitionToken = ctx.transitionToken + 1
	local token: any = ctx.transitionToken
	ctx.shade.Visible = true
	ctx.shade.BackgroundTransparency = 1
	placeRestoreChip(ctx)
	TweenService:Create(ctx.shade, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(ctx.windowScale, TweenInfo.new(0.30, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = ctx.fitScale * 0.94 }):Play()
	TweenService:Create(ctx.chipScale, TweenInfo.new(0.26, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(0.30, function()
		if ctx.destroyed or token ~= ctx.transitionToken then
			return
		end
		ctx.window.Visible = false
		ctx.shade.Visible = false
		ctx.shade.BackgroundTransparency = 1
		ctx.closing = false
	end)
end

local showNavPage: any

showNavPage = function(ctx: any, id: string)
	if ctx.destroyed or ctx.currentPage == id or not ctx.pages[id] then
		return
	end
	local previous: any = ctx.currentPage
	local first: any = previous == nil
	local fromRight: any = true
	if previous ~= nil then
		fromRight = (PAGE_ORDER[id] or 1) > (PAGE_ORDER[previous] or 0)
	end
	ctx.currentPage = id
	for pageId, page in pairs(ctx.pages) do
		local activeTween: any = ctx.pageTweens[pageId]
		if activeTween then
			pcall(function()
				activeTween:Cancel()
			end)
			ctx.pageTweens[pageId] = nil
		end
		if pageId == id then
			page.Visible = true
			if first then
				page.Position = UDim2.fromOffset(0, 0)
			else
				page.Position = UDim2.fromOffset(fromRight and 14 or -14, 0)
				local tw: any = TweenService:Create(page, TWEEN_PAGE, { Position = UDim2.fromOffset(0, 0) })
				ctx.pageTweens[pageId] = tw
				tw:Play()
			end
		else
			page.Visible = false
			page.Position = UDim2.fromOffset(0, 0)
		end
	end
	local indicatorY: any = (PAGE_Y[id] or 32) + 7
	if first then
		ctx.navIndicator.Position = UDim2.fromOffset(7, indicatorY)
	else
		TweenService:Create(ctx.navIndicator, TWEEN_NAV, { Position = UDim2.fromOffset(7, indicatorY) }):Play()
	end
	for navId, nav in pairs(ctx.navs) do
		nav.setActive(navId == id)
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local refreshAll: any

refreshAll = function(ctx: any)
	if ctx.destroyed or ctx.gui == nil then
		return
	end
	for index = 1, #ctx.refreshers do
		local ok, err = pcall(ctx.refreshers[index])
		if not ok then
			ctx.refreshErrorCount = (ctx.refreshErrorCount or 0) + 1
			if ctx.refreshErrorCount <= 3 then
				warn("SigmaAndSkibidi Fights GUI refresh error: " .. tostring(err))
			end
		end
	end
end

local destroyGui: any

destroyGui = function(ctx: any)
	if ctx.destroyed then
		return
	end
	ctx.destroyed = true
	ctx.transitionToken = ctx.transitionToken + 1
	cancelCapture(ctx)
	if ctx.gui then
		ctx.gui.visible = false
	end
	for index = 1, #ctx.connections do
		local connection: any = ctx.connections[index]
		pcall(function()
			connection:Disconnect()
		end)
	end
	table.clear(ctx.connections)
	for pageId, tw in pairs(ctx.pageTweens) do
		pcall(function()
			tw:Cancel()
		end)
		ctx.pageTweens[pageId] = nil
	end
	if ctx.hudGui then
		pcall(function()
			ctx.hudGui:Destroy()
		end)
		ctx.hudGui = nil
	end
	if ctx.screenGui then
		pcall(function()
			ctx.screenGui:Destroy()
		end)
		ctx.screenGui = nil
	end
	ctx.window = nil
	ctx.content = nil
	ctx.restoreChip = nil
	ctx.toastLabel = nil
	ctx.bgFxRoot = nil
	ctx.bgGrid = nil
	ctx.bgBolts = nil
	ctx.bgGlows = nil
end
function Gui.build(api: any): any
	if not PlayerGui then
		error("SigmaAndSkibidi Fights GUI requires PlayerGui")
	end
	local oldGui: any = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsGui")
	if oldGui then
		oldGui:Destroy()
	end
	local oldHud: any = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsHud")
	if oldHud then
		oldHud:Destroy()
	end

	local savedDots: any = true
	pcall(function()
		if getgenv().sigmaandskibidifights_dots == false then
			savedDots = false
		end
	end)
	local ctx: {[string]: any} = {
		api = api,
		config = (api and api.config) or CONFIG,
		defaults = SSF.Defaults,
		options = { hud = false, dots = savedDots },
		connections = {},
		refreshers = {},
		sheens = {},
		pages = {},
		pageTweens = {},
		navs = {},
		captureTarget = nil,
		captureLockUntil = 0,
		closing = false,
		destroyed = false,
		transitionToken = 0,
		fitScale = 1,
		currentPage = nil,
		resetArmedUntil = 0,
		unloadArmedUntil = 0,
		toastExpires = 0,
		nextRefresh = 0,
		nextDotAt = 0,
		refreshErrorCount = 0,
	}

	local gui: {[string]: any} = {
		visible = true,
		options = ctx.options,
		setVisible = function(value: any)
			if value == true then
				openWindow(ctx)
			else
				closeWindow(ctx)
			end
		end,
		refresh = function()
			refreshAll(ctx)
		end,
		destroy = function()
			destroyGui(ctx)
		end,
		isCapturing = function(): boolean
			return ctx.captureTarget ~= nil or os.clock() < ctx.captureLockUntil
		end,
	}
	ctx.gui = gui
	ctx.showPage = function(id: string)
		showNavPage(ctx, id)
	end
	ctx.refreshAll = function()
		refreshAll(ctx)
	end
	ctx.setHud = function(on: any)
		ctx.options.hud = on == true
		pcall(function()
			getgenv().sigmaandskibidifights_hud = ctx.options.hud
		end)
		refreshAll(ctx)
	end
	ctx.setDots = function(on: any)
		ctx.options.dots = on == true
		if ctx.bgFxRoot then
			ctx.bgFxRoot.Visible = ctx.options.dots
		end
		pcall(function()
			getgenv().sigmaandskibidifights_dots = ctx.options.dots
		end)
		refreshAll(ctx)
	end

	local screenGui: any = new("ScreenGui", {
		Name = "SigmaAndSkibidiFightsGui",
		DisplayOrder = 50,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, PlayerGui)
	ctx.screenGui = screenGui

	local shade: any = new("Frame", {
		Name = "Shade",
		Active = true,
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 60,
	}, screenGui)
	ctx.shade = shade

	local window: any = new("Frame", {
		Name = "Window",
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(920, 600),
		ZIndex = 2,
	}, screenGui)
	ctx.window = window
	rounded(window, 10)
	stroke(window, PAL.Stroke, 1)
	paintGradient(window, Color3.fromRGB(12, 14, 20), PAL.BaseDeep, 90)
	local windowScale: any = new("UIScale", { Scale = 1 }, window)
	ctx.windowScale = windowScale

	local titleBar: any = new("Frame", {
		Name = "TitleBar",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(920, 52),
		ZIndex = 4,
	}, window)
	paintGradient(titleBar, Color3.fromRGB(43, 49, 64), Color3.fromRGB(11, 13, 18), 90)
	new("Frame", {
		Name = "TopHairline",
		Active = false,
		BackgroundColor3 = PAL.White,
		BackgroundTransparency = 0.86,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 0),
		Size = UDim2.fromOffset(904, 1),
		ZIndex = 7,
	}, titleBar)
	new("Frame", {
		Name = "BottomBorder",
		Active = false,
		BackgroundColor3 = PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(920, 1),
		ZIndex = 5,
	}, titleBar)
	local accentUnderline: any = new("Frame", {
		Name = "AccentUnderline",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(340, 1),
		ZIndex = 6,
	}, titleBar)
	paintGradient(accentUnderline, PAL.AccentHover, PAL.AccentDeep, 0)
	local titleSweep: any = new("Frame", {
		Name = "TitleSweep",
		Active = false,
		BackgroundColor3 = PAL.AccentSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-180, 51),
		Size = UDim2.fromOffset(180, 1),
		ZIndex = 6,
	}, titleBar)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, titleSweep)
	ctx.titleSweep = titleSweep

	local emblem: any = new("Frame", {
		Name = "Emblem",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 9),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 7,
	}, titleBar)
	rounded(emblem, 8)
	stroke(emblem, PAL.AccentSoft, 1, 0.45)
	paintGradient(emblem, PAL.AccentHover, PAL.AccentDeep, 90)
	makeLabel({
		Parent = emblem,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = "S",
		TextColor3 = PAL.Text,
		TextSize = 21,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 8,
	})
	makeLabel({
		Parent = titleBar,
		Position = UDim2.fromOffset(58, 5),
		Size = UDim2.fromOffset(300, 24),
		Font = FONT_HEAD,
		RichText = true,
		Text = "SIGMA<font color=\"#ff5c66\">AND</font>SKIBIDI <font color=\"#ff8288\">FIGHTS</font>",
		TextColor3 = PAL.Text,
		TextSize = 20,
		ZIndex = 7,
	})
	makeLabel({
		Parent = titleBar,
		Position = UDim2.fromOffset(59, 28),
		Size = UDim2.fromOffset(260, 12),
		Font = FONT_BOLD,
		Text = "TSB AUTO FIGHT - v" .. SSF.Version,
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 7,
	})
	local dragBar: any = makeButton({
		Parent = titleBar,
		Name = "DragBar",
		Position = UDim2.fromOffset(252, 0),
		Size = UDim2.fromOffset(300, 52),
		Text = "",
		ZIndex = 8,
	})
	ctx.dragBar = dragBar

	local pingChip: any = new("Frame", {
		Name = "PingChip",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(566, 13),
		Size = UDim2.fromOffset(94, 26),
		ZIndex = 10,
	}, titleBar)
	rounded(pingChip, 13)
	stroke(pingChip, PAL.Stroke, 1)
	paintGradient(pingChip, Color3.fromRGB(23, 26, 36), PAL.BaseDeep, 90)
	local pingDot: any = new("Frame", {
		Name = "PingDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(11, 11),
		Size = UDim2.fromOffset(5, 5),
		ZIndex = 11,
	}, pingChip)
	rounded(pingDot, 3)
	makeLabel({ Parent = pingChip, Position = UDim2.fromOffset(21, 8), Size = UDim2.fromOffset(32, 10), Font = FONT_BOLD, Text = "PING", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 11 })
	local pingChipLabel: any = makeLabel({ Parent = pingChip, Position = UDim2.fromOffset(48, 3), Size = UDim2.fromOffset(38, 20), Font = FONT_HEAD, Text = "-- ms", TextColor3 = PAL.Dim, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 11 })
	ctx.pingDot = pingDot
	ctx.pingChipLabel = pingChipLabel

	local keyChip: any = new("Frame", {
		Name = "KeyChip",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(668, 13),
		Size = UDim2.fromOffset(100, 26),
		ZIndex = 10,
	}, titleBar)
	rounded(keyChip, 13)
	stroke(keyChip, PAL.Stroke, 1)
	paintGradient(keyChip, Color3.fromRGB(23, 26, 36), PAL.BaseDeep, 90)
	makeLabel({ Parent = keyChip, Position = UDim2.fromOffset(10, 8), Size = UDim2.fromOffset(40, 10), Font = FONT_BOLD, Text = "TOGGLE", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 11 })
	local keyBadge: any = new("Frame", {
		Name = "Badge",
		Active = false,
		BackgroundColor3 = PAL.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(50, 4),
		Size = UDim2.fromOffset(42, 18),
		ZIndex = 11,
	}, keyChip)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local topKeyLabel: any = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 12 })
	ctx.topKeyLabel = topKeyLabel

	local hideButton: any = makeButton({
		Parent = titleBar,
		Name = "HideButton",
		Position = UDim2.fromOffset(796, 12),
		Size = UDim2.fromOffset(108, 28),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		Font = FONT_BOLD,
		Text = "HIDE GUI",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 10,
	})
	rounded(hideButton, 14)
	local hideStroke: any = stroke(hideButton, PAL.Stroke, 1)
	attachPress(ctx, hideButton)
	track(ctx, hideButton.MouseEnter, function()
		TweenService:Create(hideButton, TWEEN_FAST, { BackgroundColor3 = PAL.RaisedHover, BackgroundTransparency = 0 }):Play()
		TweenService:Create(hideStroke, TWEEN_FAST, { Color = PAL.Muted }):Play()
		hideButton.TextColor3 = PAL.Text
	end)
	track(ctx, hideButton.MouseLeave, function()
		TweenService:Create(hideButton, TWEEN_FAST, { BackgroundColor3 = PAL.SurfaceHi, BackgroundTransparency = 0 }):Play()
		TweenService:Create(hideStroke, TWEEN_FAST, { Color = PAL.Stroke }):Play()
		hideButton.TextColor3 = PAL.Muted
	end)
	track(ctx, hideButton.Activated, function()
		if ctx.gui then
			ctx.gui.setVisible(false)
		end
	end)

	local sidebar: any = new("Frame", {
		Name = "Sidebar",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 52),
		Size = UDim2.fromOffset(232, 548),
		ZIndex = 4,
	}, window)
	paintGradient(sidebar, Color3.fromRGB(20, 23, 33), PAL.BaseDeep, 90)
	new("Frame", {
		Name = "Edge",
		Active = false,
		BackgroundColor3 = PAL.StrokeSoft,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(231, 0),
		Size = UDim2.fromOffset(1, 548),
		ZIndex = 5,
	}, sidebar)
	makeLabel({ Parent = sidebar, Position = UDim2.fromOffset(16, 18), Size = UDim2.fromOffset(200, 11), Font = FONT_BOLD, Text = "NAVIGATION", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local navIndicator: any = new("Frame", {
		Name = "NavIndicator",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(7, 39),
		Size = UDim2.fromOffset(4, 24),
		ZIndex = 6,
	}, sidebar)
	rounded(navIndicator, 2)
	paintGradient(navIndicator, PAL.AccentHover, PAL.AccentDeep, 90)
	ctx.navIndicator = navIndicator

	local navDefs: any = {
		{ id = "home", index = "01", label = "HOME", sub = "OVERVIEW" },
		{ id = "main", index = "02", label = "MAIN", sub = "AUTO FIGHT" },
		{ id = "block", index = "03", label = "BLOCK", sub = "HUMANIZED" },
		{ id = "brain", index = "04", label = "BRAIN", sub = "LEARNING" },
		{ id = "extras", index = "05", label = "EXTRAS", sub = "TOOLS" },
		{ id = "settings", index = "06", label = "SETTINGS", sub = "INTERFACE" },
	}
	for index, def in ipairs(navDefs) do
		local navY: any = 32 + (index - 1) * 42
		ctx.navs[def.id] = makeNav(ctx, sidebar, def, navY)
	end

	local statusCard: any = makePanel(ctx, sidebar, 14, 288, 204, 128, { radius = 8 })
	local sideRing: any = new("Frame", {
		Name = "StatusRing",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 6,
	}, statusCard)
	rounded(sideRing, 6)
	local sideDot: any = new("Frame", {
		Name = "StatusDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(15, 15),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 7,
	}, statusCard)
	rounded(sideDot, 3)
	ctx.sideRing = sideRing
	ctx.sideDot = sideDot
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(30, 12), Size = UDim2.fromOffset(150, 11), Font = FONT_BOLD, Text = "STATUS", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	ctx.sideStatusLabel = makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(14, 28), Size = UDim2.fromOffset(176, 26), Font = FONT_HEAD, Text = "STANDBY", TextColor3 = PAL.Dim, TextSize = 20, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
	addDivider(statusCard, 14, 60, 176)
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(14, 70), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "TOGGLE KEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	ctx.sideKeyLabel = makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(108, 66), Size = UDim2.fromOffset(82, 18), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
	addDivider(statusCard, 14, 88, 176)
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(14, 98), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "PING", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	ctx.sidePingLabel = makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(108, 94), Size = UDim2.fromOffset(82, 18), Font = FONT_HEAD, Text = "-- ms", TextColor3 = PAL.Dim, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })

	makeLabel({ Parent = sidebar, Position = UDim2.fromOffset(14, 512), Size = UDim2.fromOffset(204, 14), Font = FONT_BOLD, Text = "v" .. SSF.Version .. " - TSB AUTO FIGHT", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })
	makeLabel({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, 528),
		Size = UDim2.fromOffset(204, 16),
		Font = FONT_BOLD,
		Text = "Auto Block: Original work by Ayer (@aristooey)",
		TextColor3 = PAL.Muted,
		TextSize = 7,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})

	local content: any = new("Frame", {
		Name = "Content",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Position = UDim2.fromOffset(232, 52),
		Size = UDim2.fromOffset(688, 548),
		ZIndex = 3,
	}, window)
	ctx.content = content
	local ambient: any = new("Frame", {
		Name = "Ambient",
		Active = false,
		BackgroundColor3 = PAL.Accent,
		BackgroundTransparency = 0.95,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(430, -130),
		Rotation = 18,
		Size = UDim2.fromOffset(320, 260),
		ZIndex = 1,
	}, content)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 45,
	}, ambient)
	buildBackground(ctx, content)

	local restoreChip: any = makeButton({
		Name = "RestoreChip",
		Parent = screenGui,
		Position = UDim2.fromOffset(18, 148),
		Size = UDim2.fromOffset(70, 36),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 70,
	})
	rounded(restoreChip, 8)
	local restoreStroke: any = stroke(restoreChip, PAL.AccentDeep, 1)
	local restoreLabel: any = makeLabel({
		Parent = restoreChip,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = "S&S",
		TextColor3 = PAL.AccentSoft,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 72,
	})
	local chipScale: any = new("UIScale", { Scale = 1 }, restoreChip)
	ctx.restoreChip = restoreChip
	ctx.restoreStroke = restoreStroke
	ctx.restoreLabel = restoreLabel
	ctx.chipScale = chipScale

	local toast: any = makeLabel({
		Name = "Toast",
		Parent = screenGui,
		AnchorPoint = Vector2.new(0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = PAL.BaseDeep,
		BackgroundTransparency = 0.04,
		BorderSizePixel = 0,
		Font = FONT_BOLD,
		Position = UDim2.new(0.5, 0, 0, 62),
		Size = UDim2.new(0, 0, 0, 26),
		Text = "",
		TextColor3 = PAL.AccentSoft,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false,
		ZIndex = 80,
	})
	rounded(toast, 6)
	stroke(toast, PAL.AccentDeep, 1)
	padding(toast, 14, 14, 0, 0)
	ctx.toastLabel = toast

	buildHud(ctx)

	buildHome(ctx, makePage(ctx, "home"))
	buildMain(ctx, makePage(ctx, "main"))
	buildBlock(ctx, makePage(ctx, "block"))
	buildBrain(ctx, makePage(ctx, "brain"))
	buildExtras(ctx, makePage(ctx, "extras"))
	buildSettings(ctx, makePage(ctx, "settings"))

	addRefresher(ctx, function()
		local config: any = ctx.config
		local ms: any = pingMilliseconds()
		local pText: any = pingText(ms)
		local pColor: any = pingColor(ms)
		ctx.pingChipLabel.Text = pText
		ctx.pingChipLabel.TextColor3 = pColor
		ctx.pingDot.BackgroundColor3 = pColor
		ctx.sidePingLabel.Text = pText
		ctx.sidePingLabel.TextColor3 = pColor
		ctx.topKeyLabel.Text = keyLabel(config.Keys.Toggle)
		ctx.sideKeyLabel.Text = keyLabel(config.Keys.Toggle)

		local fightOn: any = config.Fights.Enabled == true
		local blockOn: any = config.AutoBlock.Enabled == true
		local trainingOn: any = config.Brain.Training == true
		local status: any = "STANDBY"
		local color: any = PAL.Dim
		if fightOn then
			status = trainingOn and "TRAINING" or "ARMED"
			color = trainingOn and PAL.Success or PAL.AccentSoft
		elseif blockOn then
			status = "BLOCK ONLY"
			color = PAL.Ember
		end
		ctx.sideStatusLabel.Text = status
		ctx.sideStatusLabel.TextColor3 = color
		ctx.sideDot.BackgroundColor3 = color
		ctx.sideRing.BackgroundColor3 = color
		updateHud(ctx)
	end)

	local windowDragging: any = false
	local dragStartMouse: any = Vector2.zero
	local dragStartCenter: any = Vector2.zero
	local chipDragging: any = false
	local chipMoved: any = false
	local chipStartMouse: any = Vector2.zero
	local chipStartPos: any = Vector2.zero

	track(ctx, dragBar.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			windowDragging = true
			dragStartMouse = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
			local absPos: any = ctx.window.AbsolutePosition
			local absSize: any = ctx.window.AbsoluteSize
			local basePos: any = ctx.screenGui.AbsolutePosition
			dragStartCenter = Vector2.new(absPos.X - basePos.X + absSize.X / 2, absPos.Y - basePos.Y + absSize.Y / 2)
		end
	end)

	track(ctx, restoreChip.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			chipDragging = true
			chipMoved = false
			chipStartMouse = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
			local absPos: any = restoreChip.AbsolutePosition
			local basePos: any = screenGui.AbsolutePosition
			chipStartPos = Vector2.new(absPos.X - basePos.X, absPos.Y - basePos.Y)
		end
	end)

	track(ctx, restoreChip.MouseEnter, function()
		if not chipDragging then
			TweenService:Create(restoreChip, TWEEN_FAST, { BackgroundColor3 = PAL.RaisedHover }):Play()
			TweenService:Create(restoreStroke, TWEEN_FAST, { Color = PAL.AccentSoft }):Play()
		end
	end)
	track(ctx, restoreChip.MouseLeave, function()
		if not chipDragging then
			TweenService:Create(restoreChip, TWEEN_FAST, { BackgroundColor3 = PAL.SurfaceHi }):Play()
			TweenService:Create(restoreStroke, TWEEN_FAST, { Color = PAL.AccentDeep }):Play()
		end
	end)

	track(ctx, UserInputService.InputChanged, function(inputObject: any)
		local isMove: any = inputObject.UserInputType == Enum.UserInputType.MouseMovement or inputObject.UserInputType == Enum.UserInputType.Touch
		if not isMove then
			return
		end
		local mousePos: any = Vector2.new(inputObject.Position.X, inputObject.Position.Y)
		local delta: any = mousePos - dragStartMouse
		if windowDragging then
			local vx, vy = viewportSize(ctx)
			local absSize: any = ctx.window.AbsoluteSize
			local ww: any = absSize.X > 0 and absSize.X or (920 * ctx.fitScale)
			local wh: any = absSize.Y > 0 and absSize.Y or (600 * ctx.fitScale)
			local minX: any = ww / 2 + 8
			local maxX: any = math.max(minX, vx - ww / 2 - 8)
			local minY: any = wh / 2 + 8
			local maxY: any = math.max(minY, vy - wh / 2 - 8)
			local cx: any = math.clamp(dragStartCenter.X + delta.X, minX, maxX)
			local cy: any = math.clamp(dragStartCenter.Y + delta.Y, minY, maxY)
			ctx.window.Position = UDim2.fromOffset(cx, cy)
		end
		if chipDragging then
			local chipDelta: any = mousePos - chipStartMouse
			if chipDelta.Magnitude > 3 then
				chipMoved = true
			end
			if chipMoved then
				local x, y = clampChipPosition(ctx, chipStartPos.X + chipDelta.X, chipStartPos.Y + chipDelta.Y)
				ctx.restoreChip.Position = UDim2.fromOffset(x, y)
			end
		end
	end)

	track(ctx, UserInputService.InputEnded, function(inputObject: any)
		if inputObject.UserInputType ~= Enum.UserInputType.MouseButton1 and inputObject.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
		if windowDragging then
			windowDragging = false
		end
		if chipDragging then
			chipDragging = false
			if chipMoved then
				local pos: any = ctx.restoreChip.Position
				local x, y = clampChipPosition(ctx, pos.X.Offset, pos.Y.Offset)
				ctx.restoreChip.Position = UDim2.fromOffset(x, y)
				pcall(function()
					getgenv().sigmaandskibidifights_restore_pos = { X = x, Y = y }
				end)
				TweenService:Create(ctx.restoreChip, TWEEN_FAST, { BackgroundColor3 = PAL.SurfaceHi }):Play()
				TweenService:Create(ctx.restoreStroke, TWEEN_FAST, { Color = PAL.AccentDeep }):Play()
			else
				openWindow(ctx)
			end
			chipMoved = false
		end
	end)

	track(ctx, screenGui:GetPropertyChangedSignal("AbsoluteSize"), function()
		if ctx.destroyed then
			return
		end
		computeFitScale(ctx)
		if ctx.gui and ctx.gui.visible and not ctx.closing then
			ctx.windowScale.Scale = ctx.fitScale
		end
		if ctx.restoreChip and ctx.restoreChip.Visible and not chipDragging then
			local pos: any = ctx.restoreChip.Position
			local x, y = clampChipPosition(ctx, pos.X.Offset, pos.Y.Offset)
			ctx.restoreChip.Position = UDim2.fromOffset(x, y)
		end
	end)

	track(ctx, UserInputService.InputBegan, function(inputObject: any, _gameProcessed: boolean)
		handleCaptureInput(ctx, inputObject)
	end)

	track(ctx, RunService.RenderStepped, function()
		if ctx.destroyed then
			return
		end
		local now: any = os.clock()
		if ctx.toastLabel and ctx.toastLabel.Visible and now >= (ctx.toastExpires or 0) then
			ctx.toastLabel.Visible = false
		end
		if ctx.gui and ctx.gui.visible and not ctx.closing then
			for index = 1, #ctx.sheens do
				local sheenGradient: any = ctx.sheens[index]
				if sheenGradient then
					local phase: any = (now * 0.115 + index * 0.173) % 1
					sheenGradient.Offset = Vector2.new(-0.9 + phase * 1.8, 0)
				end
			end
			if ctx.titleSweep then
				local cycle: any = now % 5.2
				local p: any = math.min(1, cycle / 3.4)
				local eased: any = p * p * (3 - 2 * p)
				ctx.titleSweep.Position = UDim2.fromOffset(-180 + eased * 1100, 51)
			end
			if ctx.sideRing then
				local pulse: any = 0.5 + 0.5 * math.sin(now * 2.6)
				ctx.sideRing.BackgroundTransparency = 0.35 + pulse * 0.5
			end
			if ctx.options.dots ~= false and now >= (ctx.nextDotAt or 0) then
				ctx.nextDotAt = now + 0.08
				local grid: any = ctx.bgGrid
				if grid then
					local shimmer: any = 0.5 + 0.5 * math.sin(now * 1.35)
					grid.ImageTransparency = 0.8 + shimmer * 0.12
				end
				local bolts: any = ctx.bgBolts
				if bolts then
					for index = 1, #bolts do
						local bolt: any = bolts[index]
						local pulse: any = 0.5 + 0.5 * math.sin(now * 3.4 + index * 1.9)
						local count: any = #bolt.segments
						for s = 1, count do
							local travel: any = (now * 4.2 + index * 0.37 - s * 0.16) % 2
							local flick: any = math.abs(travel - 1)
							bolt.segments[s].BackgroundTransparency = 0.3 + flick * 0.55 + (1 - pulse) * 0.08
							bolt.halos[s].BackgroundTransparency = 0.82 + flick * 0.12
						end
						for j = 1, #bolt.joints do
							bolt.joints[j].BackgroundTransparency = 0.22 + (1 - pulse) * 0.5
						end
					end
				end
				local glows: any = ctx.bgGlows
				if glows then
					for index = 1, #glows do
						local glow: any = glows[index]
						local pulse: any = 0.5 + 0.5 * math.sin(now * 1.15 + index * 2.1)
						glow.frame.BackgroundTransparency = math.clamp(glow.base + pulse * 0.04, 0, 1)
					end
				end
			end
		end
		if now >= (ctx.nextRefresh or 0) then
			ctx.nextRefresh = now + 0.2
			if ctx.refreshAll then
				ctx.refreshAll()
			end
		end
	end)

	computeFitScale(ctx)
	ctx.windowScale.Scale = ctx.fitScale
	ctx.showPage("home")
	ctx.refreshAll()
	return gui
end

SSF.Gui = Gui
end

-- module: main.luau
-- Main wiring
local active: any = true
local hotkeyConnection: any = nil

local previousUnload: any = getgenv().sigmaandskibidifights_unload
if type(previousUnload) == "function" then
	pcall(previousUnload)
end
local legacyBlock: any = getgenv().M1AutoBlock
if type(legacyBlock) == "table" and type(legacyBlock.stop) == "function" then
	pcall(legacyBlock.stop)
end
for _, guiName in ipairs({"SigmaAndSkibidiFightsGui", "SigmaAndSkibidiGui", "SigmaAndShibiGui", "SkibidiAndSigmaGui"}) do
	local stale: any = PlayerGui:FindFirstChild(guiName)
	if stale then
		stale:Destroy()
	end
end

local humanize: any = SSF.Humanize
local world: any = SSF.World
local input: any = SSF.Input
local recorder: any = SSF.Recorder
local autoBlock: any = SSF.AutoBlock
local brain: any = SSF.Brain
local extras: any = SSF.Extras
local guiModule: any = SSF.Gui

local keyByName: any = {}
for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
	keyByName[item.Name] = item
end

local keyFor: any

keyFor = function(bindingName: any)
	local value: any = CONFIG.Keys[bindingName]
	if type(value) == "string" then
		return keyByName[value] or keyByName[value:upper()] or keyByName[value:lower()]
	end
	return nil
end

local api: any = {
	version = SSF.Version,
	name = SSF.Name,
	config = CONFIG,
	humanize = humanize,
	world = world,
	input = input,
	recorder = recorder,
	autoblock = autoBlock,
	brain = brain,
	extras = extras,
	enabled = false,
	gui = nil,
}

local refreshGui: any

refreshGui = function()
	if api.gui and type(api.gui.refresh) == "function" then
		pcall(api.gui.refresh)
	end
end

local setEnabled: any

setEnabled = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	api.enabled = enabled
	CONFIG.Fights.Enabled = enabled
	CONFIG.AutoBlock.Enabled = enabled
	if brain and type(brain.setEnabled) == "function" then
		pcall(brain.setEnabled, enabled)
	end
	if autoBlock and type(autoBlock.setEnabled) == "function" then
		pcall(autoBlock.setEnabled, enabled)
	end
	if not enabled and input and type(input.stop) == "function" then
		pcall(input.stop)
	end
	refreshGui()
	return api.enabled
end

local setAutoBlock: any

setAutoBlock = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	CONFIG.AutoBlock.Enabled = enabled
	if autoBlock and type(autoBlock.setEnabled) == "function" then
		pcall(autoBlock.setEnabled, enabled)
	end
	refreshGui()
	return enabled
end

local setTraining: any

setTraining = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	if brain and type(brain.setTraining) == "function" then
		pcall(brain.setTraining, enabled)
	end
	refreshGui()
	return enabled
end

local setRecorder: any

setRecorder = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	if recorder and type(recorder.setEnabled) == "function" then
		pcall(recorder.setEnabled, enabled)
	elseif CONFIG.Recorder ~= nil then
		CONFIG.Recorder.Enabled = enabled
	end
	if CONFIG.Brain ~= nil then
		CONFIG.Brain.LearnFromMe = enabled
	end
	refreshGui()
	return enabled
end

local clearRecording: any

clearRecording = function()
	if not active then
		return false
	end
	if recorder and type(recorder.clear) == "function" then
		local ok, cleared = pcall(recorder.clear)
		refreshGui()
		return ok and cleared == true
	end
	refreshGui()
	return false
end

local setTargetMode: any

setTargetMode = function(mode: any, key: any, label: any)
	if not active then
		return false
	end
	local targetMode: any = mode == "Target" and "Target" or "Auto"
	if brain and type(brain.setTargetMode) == "function" then
		pcall(brain.setTargetMode, targetMode, key, label)
	else
		CONFIG.Fights.TargetMode = targetMode
		if targetMode == "Target" then
			CONFIG.Fights.TargetKey = tostring(key or "")
			CONFIG.Fights.TargetLabel = tostring(label or "")
		else
			CONFIG.Fights.TargetKey = ""
			CONFIG.Fights.TargetLabel = ""
		end
	end
	refreshGui()
	return targetMode
end

local setUltimate: any

setUltimate = function(enabled: any, mode: any)
	if not active then
		return CONFIG.Fights.UseUltimate == true, CONFIG.Fights.UltimateMode or "Auto"
	end
	local on: any = nil
	if enabled ~= nil then
		on = enabled == true
	end
	local selected: any = nil
	if mode == "Auto" or mode == "Recover" or mode == "Counter" then
		selected = mode
	end
	if brain and type(brain.setUltimate) == "function" then
		local ok, resOn, resMode = pcall(brain.setUltimate, on, selected)
		if ok then
			refreshGui()
			return resOn == true, resMode
		end
	end
	if on ~= nil then
		CONFIG.Fights.UseUltimate = on
	end
	if selected ~= nil then
		CONFIG.Fights.UltimateMode = selected
	end
	refreshGui()
	return CONFIG.Fights.UseUltimate == true, CONFIG.Fights.UltimateMode or "Auto"
end

local saveBrain: any

saveBrain = function()
	if not active then
		return false
	end
	if brain and type(brain.save) == "function" then
		local ok, saved = pcall(brain.save)
		return ok and saved == true
	end
	return false
end

local resetBrain: any

resetBrain = function()
	if not active then
		return false
	end
	local cleared: any = false
	if brain and type(brain.resetLearning) == "function" then
		local ok, result = pcall(brain.resetLearning)
		cleared = ok and result == true
	end
	refreshGui()
	return cleared
end

local callExtras: any

callExtras = function(name: any, ...: any)
	if not active or extras == nil or type(extras[name]) ~= "function" then
		return false
	end
	local ok, value = pcall(extras[name], ...)
	return ok and value == true
end

local exportBrain: any

exportBrain = function()
	if not active or extras == nil or type(extras.exportBrain) ~= "function" then
		return false
	end
	local ok, success = pcall(extras.exportBrain)
	refreshGui()
	return ok and success == true
end

local importBrain: any

importBrain = function(mode: any)
	if not active or extras == nil or type(extras.importBrain) ~= "function" then
		return false
	end
	local ok, success = pcall(extras.importBrain, mode)
	refreshGui()
	return ok and success == true
end

local unload: any

unload = function()
	if not active then
		return true
	end
	active = false
	api.enabled = false
	if hotkeyConnection then
		hotkeyConnection:Disconnect()
		hotkeyConnection = nil
	end
	if extras and type(extras.stop) == "function" then
		pcall(extras.stop)
	end
	if brain then
		if type(brain.setEnabled) == "function" then
			pcall(brain.setEnabled, false)
		end
		if type(brain.stop) == "function" then
			pcall(brain.stop)
		end
	end
	if recorder then
		if type(recorder.setEnabled) == "function" then
			pcall(recorder.setEnabled, false)
		end
		if type(recorder.save) == "function" then
			pcall(recorder.save)
		end
		if type(recorder.stop) == "function" then
			pcall(recorder.stop)
		end
	end
	if autoBlock then
		if type(autoBlock.setEnabled) == "function" then
			pcall(autoBlock.setEnabled, false)
		end
		if type(autoBlock.stop) == "function" then
			pcall(autoBlock.stop)
		end
	end
	if input then
		if type(input.stop) == "function" then
			pcall(input.stop)
		end
		if type(input.destroy) == "function" then
			pcall(input.destroy)
		end
	end
	if world and type(world.clear) == "function" then
		pcall(world.clear)
	end
	if api.gui then
		if type(api.gui.destroy) == "function" then
			pcall(api.gui.destroy)
		end
		api.gui = nil
	end
	CONFIG.Fights.Enabled = false
	CONFIG.AutoBlock.Enabled = false
	CONFIG.Recorder.Enabled = false
	CONFIG.Brain.LearnFromMe = false
	if getgenv().sigmaandskibidifights == api then
		getgenv().sigmaandskibidifights = nil
	end
	if getgenv().sigmaandskibidifights_unload == unload then
		getgenv().sigmaandskibidifights_unload = nil
	end
	return true
end

api.setEnabled = setEnabled
api.setAutoBlock = setAutoBlock
api.setTraining = setTraining
api.setRecorder = setRecorder
api.clearRecording = clearRecording
api.setTargetMode = setTargetMode
api.setUltimate = setUltimate
api.setAutoTarget = function()
	return setTargetMode("Auto")
end
api.saveBrain = saveBrain
api.resetBrain = resetBrain
api.exportBrain = exportBrain
api.importBrain = importBrain
api.applyProfile = function(id: any)
	if not active or extras == nil or type(extras.applyProfile) ~= "function" then
		return false
	end
	local ok, success = pcall(extras.applyProfile, id)
	refreshGui()
	return ok and success == true
end
api.saveConfig = function()
	return callExtras("saveConfig")
end
api.resetConfig = function()
	return callExtras("resetPreferences")
end
api.unload = unload
api.toggle = function()
	return setEnabled(not api.enabled)
end
api.toggleAutoBlock = function()
	return setAutoBlock(not CONFIG.AutoBlock.Enabled)
end

getgenv().sigmaandskibidifights = api

if brain and type(brain.start) == "function" then
	pcall(brain.start)
end
if autoBlock and type(autoBlock.start) == "function" then
	pcall(autoBlock.start)
end
if recorder and type(recorder.start) == "function" then
	pcall(recorder.start)
end
CONFIG.Fights.Enabled = false
CONFIG.AutoBlock.Enabled = false
CONFIG.Brain.Training = false
CONFIG.Brain.LearnFromMe = false
if recorder and type(recorder.setEnabled) == "function" then
	pcall(recorder.setEnabled, false)
end
if brain and type(brain.setEnabled) == "function" then
	pcall(brain.setEnabled, false)
end
if autoBlock and type(autoBlock.setEnabled) == "function" then
	pcall(autoBlock.setEnabled, false)
end
if extras and type(extras.start) == "function" then
	pcall(extras.start)
end
api.enabled = false

if guiModule and type(guiModule.build) == "function" then
	local built, gui = pcall(guiModule.build, api)
	if built and type(gui) == "table" then
		api.gui = gui
	else
		warn("SigmaAndSkibidi Fights: GUI failed to build (" .. tostring(gui) .. ")")
	end
end

hotkeyConnection = UserInputService.InputBegan:Connect(function(inputObject: any, gameProcessed: any)
	if not active or gameProcessed then
		return
	end
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if api.gui and type(api.gui.isCapturing) == "function" and api.gui.isCapturing() then
		return
	end
	local pressed: any = inputObject.KeyCode
	if pressed == nil or pressed == Enum.KeyCode.Unknown then
		return
	end
	if pressed == keyFor("Toggle") then
		setEnabled(not api.enabled)
	elseif pressed == keyFor("Gui") then
		if api.gui and type(api.gui.setVisible) == "function" then
			api.gui.setVisible(not api.gui.visible)
		end
	elseif pressed == keyFor("AutoBlock") then
		setAutoBlock(not CONFIG.AutoBlock.Enabled)
	end
end)

getgenv().sigmaandskibidifights_unload = unload

SSF.Main = api
return api
