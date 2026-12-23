--[[
  SigmaAndSkibidi Fights
  TSB auto-fight script with a humanized auto block and a self-learning fight brain.

  Auto block: Original work by Ayer (@aristooey)
  Source: https://gitlab.com/aristooey/open-source
  License: MIT License with Attribution Requirement (see LICENSE)

  This file keeps the credit "Original work by Ayer (@aristooey)" visibly in the
  script interface (Home tab) and in the repository README and LICENSE.
]]

-- module: build_header.lua
local SSF: any = {}
local ipairs: any = ipairs
local pairs: any = pairs
SSF.Version = "1.3.0"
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
		Moveset = "HeroHunter",
		Style = "Normal",
		UseSkills = true,
		UseCombos = true,
		UseTechs = true,
		UseDashes = true,
		UseSideDashes = true,
		AutoAim = true,
		HumanAim = true,
		GuardApproach = true,
		TargetMode = "Auto",
		TargetKey = "",
		TargetLabel = "",
		Aggression = 0.55,
		DashCooldown = 3.0,
		SkillCooldown = 4.0,
		ForwardDashCooldown = 5.0,
		SideDashCooldown = 2.0,
		SkillCooldowns = {
			FlowingWater = 17.0,
			LethalWhirlwind = 20.0,
			HuntersGrasp = 15.0,
			PreysPeril = 17.0,
		},
	},
	AutoBlock = {
		Enabled = false,
		blockM1 = true,
		blockDash = true,
		blockConsecutivePunches = true,
		blockLethalWhirlwindStream = true,
		blockBindingCloth = true,
		facingCheck = true,
		autoM1 = true,
		rotate = true,
		rotateMethod = "BodyGyro",
		rescale = 1.0,
		Humanize = true,
		ReactionMin = 0.14,
		ReactionMax = 0.24,
		SlowChance = 0.08,
		SlowExtraMax = 0.12,
		MissChance = 0.03,
		HoldJitter = 0.035,
		CounterDelayMin = 0.08,
		CounterDelayMax = 0.16,
	},
	Brain = {
		Training = false,
		LearningRate = 0.35,
		Exploration = 0.06,
		SaveEvery = 20,
		Humanize = true,
		APMLimit = 320,
		AimStyle = "Human",
		LearnFromMe = false,
		PatternWeight = 0.45,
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
}

local CONFIG = SSF.Config

SSF.Defaults = {
	Fights = table.clone(CONFIG.Fights),
	AutoBlock = table.clone(CONFIG.AutoBlock),
	Brain = table.clone(CONFIG.Brain),
	Recorder = table.clone(CONFIG.Recorder),
	Keys = table.clone(CONFIG.Keys),
}

-- module: humanize.luau
do
local Humanize: any = {}

Humanize.profile = {
	ReactionMin = 0.14,
	ReactionMax = 0.24,
	SlowChance = 0.08,
	SlowExtraMax = 0.12,
	Rescale = 1.0,
}

local seed = (os.time() * 7919 + math.floor(os.clock() * 1000000)) % 2147483647
local rng = Random.new(seed)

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
	local u1 = math.max(rng:NextNumber(), 1e-9)
	local u2 = rng:NextNumber()
	local z = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
	local value = mean + z * deviation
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
	local copy = {}
	for key, value in Humanize.profile do
		copy[key] = value
	end
	return copy
end

function Humanize.reactionDelay(minSeconds: any, maxSeconds: any, opts: any)
	opts = opts or {}
	local config = SSF and SSF.Config and SSF.Config.AutoBlock or nil
	local low = opts.min or minSeconds or (config and config.ReactionMin) or Humanize.profile.ReactionMin
	local high = opts.max or maxSeconds or (config and config.ReactionMax) or Humanize.profile.ReactionMax
	local slowChance = opts.slowChance or (config and config.SlowChance) or Humanize.profile.SlowChance
	local slowExtra = opts.slowExtra or (config and config.SlowExtraMax) or Humanize.profile.SlowExtraMax
	local scale = opts.scale or (config and config.rescale) or Humanize.profile.Rescale
	if high < low then
		low, high = high, low
	end
	low = math.max(0.02, low * scale)
	high = math.max(low, high * scale)
	local skew = rng:NextNumber() ^ 1.35
	local delay = low + (high - low) * skew
	if slowChance and slowChance > 0 and rng:NextNumber() < slowChance then
		delay += Humanize.range(0.05, math.max(0.05, slowExtra))
	end
	return math.clamp(delay, 0.02, 1.5)
end

function Humanize.holdTime(minSeconds: any, maxSeconds: any)
	local low = minSeconds or 0.07
	local high = maxSeconds or 0.13
	if high < low then
		low, high = high, low
	end
	return math.max(0.02, Humanize.range(low, high))
end

Humanize.apm = {}

local Governor = {}
Governor.__index = Governor

function Governor:tryConsume(cost: any, now: any)
	local amount = cost or 1
	local time = now or os.clock()
	local limit = self.limit
	local capacity = math.max(1, limit / 6)
	local refill = (time - self.last) * (limit / 60)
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
	local capacity = math.max(1, self.limit / 6)
	self.tokens = math.min(self.tokens, capacity)
end

function Governor:getLimit()
	return self.limit
end

function Governor:available(now: any)
	local capacity = math.max(1, self.limit / 6)
	local refill = ((now or os.clock()) - self.last) * (self.limit / 60)
	if refill > 0 then
		self.tokens = math.min(capacity, self.tokens + refill)
		self.last = now or os.clock()
	end
	return self.tokens
end

function Humanize.apm.new(first: any, second: any)
	local limit = type(first) == "number" and first or (type(second) == "number" and second or 240)
	limit = math.max(1, limit)
	local capacity = math.max(1, limit / 6)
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

local STUN_ATTRIBUTES = {"Stunned", "Ragdolled", "IsStunned", "Downed", "Knocked", "InStun"}
local STUN_CHILDREN = {"Ragdoll", "RagdollSim", "Stunned"}
local STUN_STATES = {
	[Enum.HumanoidStateType.Ragdoll] = true,
	[Enum.HumanoidStateType.PlatformStanding] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
	[Enum.HumanoidStateType.GettingUp] = true,
}

local STYLE_ATTRIBUTES = {"Character", "Style", "CharacterName", "Class", "Fighter", "StyleName"}
local STYLE_VALUES = {"Character", "Style", "CharacterName", "StyleName"}

local liveFolder = Workspace:FindFirstChild("Live")
if not liveFolder then
	task.wait(2)
	liveFolder = Workspace:FindFirstChild("Live")
end
World.live = liveFolder

local lastHealth = {}
local lastSeen = {}
local cached: { any }? = nil
local cachedAt = -1
local CACHE_LIFETIME = 0.04

local rosterCache = nil
local rosterCacheAt = -1
local ROSTER_LIFETIME = 0.1
local dummyCache = nil
local dummyCacheAt = -1
local DUMMY_LIFETIME = 0.25
local MAX_SCAN_VISITS = 6000
local MAX_SCAN_DEPTH = 8

local function rootOf(character: any)
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(character: any)
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function flat(vector: any)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function wrapAngle(angle: any)
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

local function playerLabel(player: any)
	local display = player.DisplayName
	if type(display) == "string" and #display > 0 then
		return display
	end
	return player.Name
end

local function playerKey(player: any)
	return "player:" .. tostring(player.UserId)
end

local function dummyKey(character: any)
	local fullName = character:GetFullName()
	fullName = string.gsub(fullName, "^Workspace%.", "")
	return "dummy:" .. fullName
end

local function characterKey(character: any)
	local player = Players:GetPlayerFromCharacter(character)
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
		local value = character:GetAttribute(name)
		if value == true or value == 1 then
			return true
		end
	end
	for _, name in ipairs(STUN_CHILDREN) do
		if character:FindFirstChild(name) then
			return true
		end
	end
	local humanoid = humanoidOf(character)
	if humanoid then
		if humanoid.PlatformStand then
			return true
		end
		local ok, state = pcall(function()
			return humanoid:GetState()
		end)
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
		local value = character:GetAttribute(name)
		if type(value) == "string" and #value > 0 then
			return value
		end
	end
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		for _, name in ipairs(STYLE_ATTRIBUTES) do
			local value = player:GetAttribute(name)
			if type(value) == "string" and #value > 0 then
				return value
			end
		end
		for _, name in ipairs(STYLE_VALUES) do
			local child = player:FindFirstChild(name)
			if child and child:IsA("StringValue") and #child.Value > 0 then
				return child.Value
			end
		end
	end
	for _, name in ipairs(STYLE_VALUES) do
		local child = character:FindFirstChild(name)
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

local function sameTeam(character: any)
	local mine = LocalPlayer.Team
	local player = Players:GetPlayerFromCharacter(character)
	if mine and player and player.Team and player.Team == mine then
		return true
	end
	return false
end

local function scanNonPlayerCharacters(): { any }
	local now = os.clock()
	if dummyCache ~= nil and now - dummyCacheAt < DUMMY_LIFETIME then
		local valid = true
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
	local seen = {}
	local visits = 0
	local function walk(container: any, depth: any)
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
					local humanoid = child:FindFirstChildOfClass("Humanoid")
					local root = child:FindFirstChild("HumanoidRootPart")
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

local function collectEnemyCharacters(): { any }
	local list: { any } = {}
	local seen = {}
	local function add(character: any)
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
		local humanoid = humanoidOf(character)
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

local function describe(character: any, mineRoot: any, now: any)
	local root = rootOf(character)
	local humanoid = humanoidOf(character)
	if not root or not humanoid then
		return nil
	end
	local position = root.Position
	local velocity = flat(root.AssemblyLinearVelocity)
	local flatDistance = 0
	if mineRoot then
		flatDistance = flat(position - mineRoot.Position).Magnitude
	end
	local health = humanoid.Health
	local previous = lastHealth[character]
	local lastDamageAt = 0
	if previous then
		lastDamageAt = previous.lastDamageAt
		if health < previous.health - 0.01 then
			lastDamageAt = now
		end
	end
	lastHealth[character] = {health = health, lastDamageAt = lastDamageAt}
	lastSeen[character] = now
	local style = World.charStyle(character)
	local dashing = character:GetAttribute("JustForwardDashed") == true or velocity.Magnitude >= 42
	local maxHealth = humanoid.MaxHealth
	local key, kind, label = characterKey(character)
	local player = Players:GetPlayerFromCharacter(character)
	local onTeam = sameTeam(character)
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

local function deadEntry(key: any, kind: any, label: any, character: any, mineRoot: any)
	local distance = 999
	if character then
		local root = rootOf(character)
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
	local now = os.clock()
	if not refresh and cached and now - cachedAt < CACHE_LIFETIME then
		return cached
	end
	local mine = LocalPlayer.Character
	local mineRoot = rootOf(mine)
	local list: { any } = {}
	for _, character in ipairs(collectEnemyCharacters()) do
		local info = describe(character, mineRoot, now)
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
	if stickyCharacter ~= nil then
		for _, info in ipairs(list) do
			if info.character == stickyCharacter then
				return info
			end
		end
	end
	local best = nil
	local bestScore = math.huge
	for _, info in ipairs(list) do
		local score = info.flatDistance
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
	return best
end

function World.findByKey(key: any)
	if type(key) ~= "string" or #key == 0 then
		return nil
	end
	local mine = LocalPlayer.Character
	local mineRoot = rootOf(mine)
	local now = os.clock()
	local userId = string.match(key, "^player:(%d+)$")
	if userId ~= nil then
		local player = Players:GetPlayerByUserId(tonumber(userId))
		if player == nil or player == LocalPlayer then
			return nil
		end
		local label = playerLabel(player)
		local character = player.Character
		if character ~= nil then
			local info = describe(character, mineRoot, now)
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
				local info = describe(model, mineRoot, now)
				if info ~= nil then
					info.alive = info.health > 0
					return info
				end
				return deadEntry(key, "dummy", model.Name, model, mineRoot)
			end
		end
		local label = string.match(key, "^dummy:(.+)$") or key
		return deadEntry(key, "dummy", label, nil, mineRoot)
	end
	return nil
end

function World.resolveTarget(mode: any, key: any, stickyCharacter: any, preferStunned: any)
	if mode == "Target" then
		local info = World.findByKey(key)
		if info ~= nil and info.alive == true then
			return info
		end
		return nil
	end
	local target = World.bestTarget(preferStunned ~= false, stickyCharacter)
	if target == nil and preferStunned ~= false then
		target = World.bestTarget(false, stickyCharacter)
	end
	return target
end

function World.roster(refresh: any)
	local now = os.clock()
	if not refresh and rosterCache ~= nil and now - rosterCacheAt < ROSTER_LIFETIME then
		return rosterCache
	end
	local mine = LocalPlayer.Character
	local mineRoot = rootOf(mine)
	local entries = {}
	local function addPlayerEntry(player: any)
		local character = player.Character
		local humanoid = humanoidOf(character)
		local root = rootOf(character)
		local alive = humanoid ~= nil and root ~= nil and humanoid.Health > 0
		local health = humanoid and humanoid.Health or 0
		local maxHealth = humanoid and humanoid.MaxHealth or 0
		local distance = 0
		if root and mineRoot then
			distance = flat(root.Position - mineRoot.Position).Magnitude
		end
		local isSelf = player == LocalPlayer
		local label = playerLabel(player)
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
	local dummies = {}
	for _, model in ipairs(scanNonPlayerCharacters()) do
		local humanoid = humanoidOf(model)
		local root = rootOf(model)
		if humanoid ~= nil and root ~= nil then
			local distance = 0
			if mineRoot then
				distance = flat(root.Position - mineRoot.Position).Magnitude
			end
			local health = humanoid.Health
			local maxHealth = humanoid.MaxHealth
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
	local delta = flat(toPosition - fromPosition)
	if delta.Magnitude < 0.0001 then
		return nil
	end
	return math.atan2(-delta.X, -delta.Z)
end

function World.rotateCameraToward(camera: any, targetPosition: any, maxTurn: any)
	if camera == nil then
		return
	end
	local cframe = camera.CFrame
	local position = cframe.Position
	local wanted = World.yawTo(position, targetPosition)
	if wanted == nil then
		return
	end
	local look = cframe.LookVector
	local current = 0
	if flat(look).Magnitude > 0.0001 then
		current = math.atan2(-look.X, -look.Z)
	end
	local delta = wrapAngle(wanted - current)
	local turn = delta
	if maxTurn ~= nil and maxTurn > 0 then
		turn = math.clamp(delta, -maxTurn, maxTurn)
	end
	if math.abs(turn) < 0.0002 then
		return
	end
	camera.CFrame = CFrame.new(position) * CFrame.Angles(0, turn, 0) * cframe.Rotation
end

function World.rotateRootToward(character: any, targetPosition: any, maxTurn: any)
	local root = rootOf(character)
	if root == nil then
		return
	end
	local cframe = root.CFrame
	local wanted = World.yawTo(cframe.Position, targetPosition)
	if wanted == nil then
		return
	end
	local look = cframe.LookVector
	local current = 0
	if flat(look).Magnitude > 0.0001 then
		current = math.atan2(-look.X, -look.Z)
	end
	local delta = wrapAngle(wanted - current)
	local turn = delta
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
	local cframe = camera.CFrame
	camera.CFrame = CFrame.new(cframe.Position) * CFrame.Angles(0, radians, 0) * cframe.Rotation
end

function World.turnRoot(character: any, radians: any)
	local root = rootOf(character)
	if root == nil or radians == nil or math.abs(radians) < 0.00002 then
		return
	end
	local cframe = root.CFrame
	root.CFrame = CFrame.new(cframe.Position) * CFrame.Angles(0, radians, 0) * cframe.Rotation
end

local AIRBORNE_STATES = {
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.Freefall] = true,
}

function World.me()
	local character = LocalPlayer.Character
	local root = rootOf(character)
	local humanoid = humanoidOf(character)
	local health = humanoid and humanoid.Health or 0
	local maxHealth = humanoid and humanoid.MaxHealth or 0
	local live = World.live or Workspace:FindFirstChild("Live")
	local fighting = false
	if character and live then
		fighting = character:IsDescendantOf(live)
	end
	local state = nil
	if humanoid then
		local ok, result = pcall(function()
			return humanoid:GetState()
		end)
		if ok then
			state = result
		end
	end
	local rootVelocity = root and root.AssemblyLinearVelocity or Vector3.zero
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
local Humanize = SSF.Humanize

Input.syntheticUntil = 0
local heldKeys = {}
local keyExpiry = {}
local tapToken = {}
local mouseDown = false
local mouseToken = 0
local lastWatchdog = 0
local KEY_WATCHDOG = 3.0

local function noteSynthetic()
	Input.syntheticUntil = math.max(Input.syntheticUntil or 0, os.clock() + 0.12)
end

local function sendKey(isDown: any, keyCode: any)
	if not keyCode then
		return false
	end
	noteSynthetic()
	return pcall(function()
		VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
	end)
end

local function pressMouseButton()
	noteSynthetic()
	if type(mouse1press) == "function" then
		local nativeOk = pcall(mouse1press)
		if nativeOk then
			return true
		end
	end
	return pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
	end)
end

local function releaseMouseButton()
	noteSynthetic()
	if type(mouse1release) == "function" then
		local nativeOk = pcall(mouse1release)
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
	local already = heldKeys[keyCode] == true
	if not already then
		heldKeys[keyCode] = true
		sendKey(true, keyCode)
	end
	local duration = holdFor or KEY_WATCHDOG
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
	local hold = math.clamp(tonumber(holdSeconds) or Humanize.holdTime(0.045, 0.095), 0.02, 1.5)
	local token = (tapToken[keyCode] or 0) + 1
	tapToken[keyCode] = token
	Input.keyDown(keyCode, hold + 0.3)
	task.delay(hold, function()
		if tapToken[keyCode] == token and heldKeys[keyCode] then
			Input.keyUp(keyCode)
		end
	end)
end

function Input.click(holdSeconds: any)
	local hold = math.clamp(tonumber(holdSeconds) or Humanize.holdTime(0.07, 0.13), 0.02, 2)
	mouseToken += 1
	local token = mouseToken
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
	local dir = dirKeyCode
	local temp = dir ~= nil and heldKeys[dir] ~= true
	if temp then
		Input.keyDown(dir, 0.4)
	end
	task.delay(Humanize.range(0.025, 0.055), function()
		Input.tapKey(Enum.KeyCode.Q, Humanize.holdTime(0.06, 0.11))
	end)
	if temp then
		task.delay(Humanize.range(0.18, 0.26), function()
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

local watchdog = RunService.Heartbeat:Connect(function()
	local now = os.clock()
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

local FOLDER = "SigmaAndSkibidiFights"
local SAVE_PATH = FOLDER .. "/input_v1.json"
local SAVE_VERSION = 1
local DEFAULT_MAX_EVENTS = 4000
local DEFAULT_MIN_SAMPLES = 2

local UIS = SSF.Services.UserInputService
local Input = SSF.Input

local KEY_EVENTS = {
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

local PATTERN_IDS = {
	"uppercut_1", "uppercut_2", "upper_1_2", "downslam_3",
	"m1_3_1", "m1_2_2", "m1_3_grasp", "m1_chain_3", "m1_four",
	"ker_dash", "hook_dash", "side_evade", "counter_prey",
}

local events = {}
local active = {}
local mined = nil
local minedDirty = true
local dirty = false
local started = false
local saving = false
local beganConn = nil
local endedConn = nil
local heartbeatConn = nil
local lastSaveAt = 0

local function fsFunction(name: any)
	local ok, fn = pcall(function()
		local env = _G
		if type(env) == "table" then
			local f = env[name]
			if type(f) == "function" then
				return f
			end
		end
		if type(getgenv) == "function" then
			local g = getgenv()
			if type(g) == "table" then
				local f = g[name]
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

local function maxEventsValue()
	local cfg = CONFIG.Recorder
	local n = cfg and tonumber(cfg.MaxEvents) or DEFAULT_MAX_EVENTS
	return math.clamp(math.floor(n), 64, 20000)
end

local function minSamplesValue()
	local cfg = CONFIG.Recorder
	local n = cfg and tonumber(cfg.MinSamples) or DEFAULT_MIN_SAMPLES
	return math.clamp(math.floor(n), 1, 20)
end

local function codeOf(inputObject: any)
	if inputObject == nil then
		return nil
	end
	local kind = inputObject.UserInputType
	if kind == Enum.UserInputType.MouseButton1 then
		return "M1"
	end
	if kind ~= Enum.UserInputType.Keyboard then
		return nil
	end
	return KEY_EVENTS[inputObject.KeyCode]
end

local function guiCapturing()
	local ok, api = pcall(function()
		return getgenv().sigmaandskibidifights
	end)
	if not ok or type(api) ~= "table" then
		return false
	end
	local gui = api.gui
	if type(gui) ~= "table" or type(gui.isCapturing) ~= "function" then
		return false
	end
	local okCap, capturing = pcall(gui.isCapturing)
	return okCap and capturing == true
end

local function canRecord()
	if not started then
		return false
	end
	local cfg = CONFIG.Recorder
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

local function syntheticBlocked(now: any)
	local untilAt = 0
	if Input ~= nil then
		untilAt = tonumber(Input.syntheticUntil) or 0
	end
	return now < untilAt
end

local function trimEvents()
	local maxEvents = maxEventsValue()
	if #events <= maxEvents then
		return
	end
	local drop = math.max(1, math.floor(#events / 4))
	local kept = {}
	for i = drop + 1, #events do
		kept[#kept + 1] = events[i]
	end
	events = kept
end

local function onBegan(inputObject: any, gameProcessed: any)
	if gameProcessed then
		return
	end
	if not canRecord() then
		return
	end
	local code = codeOf(inputObject)
	if code == nil or active[code] ~= nil then
		return
	end
	local now = os.clock()
	if syntheticBlocked(now) then
		return
	end
	local entry = { t = now, k = code, hold = 0 }
	events[#events + 1] = entry
	active[code] = entry
	trimEvents()
	dirty = true
	minedDirty = true
end

local function onEnded(inputObject: any, gameProcessed: any)
	local code = codeOf(inputObject)
	if code == nil then
		return
	end
	local entry = active[code]
	if entry == nil then
		return
	end
	active[code] = nil
	local now = os.clock()
	if syntheticBlocked(now) then
		return
	end
	local hold = now - entry.t
	if gameProcessed and hold < 0 then
		hold = 0
	end
	entry.hold = math.clamp(hold, 0, 5)
	minedDirty = true
	dirty = true
end

local function readSave()
	local readFn = fsFunction("readfile")
	if readFn == nil then
		return nil
	end
	local isFn = fsFunction("isfile")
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

local function sanitizeLoaded(decoded: any)
	if type(decoded) ~= "table" or decoded.version ~= SAVE_VERSION then
		return false
	end
	local raw = decoded.events
	if type(raw) ~= "table" then
		return false
	end
	local maxEvents = maxEventsValue()
	local clean = {}
	local startIndex = 1
	if #raw > maxEvents then
		startIndex = #raw - maxEvents + 1
	end
	local maxT = -math.huge
	for i = startIndex, #raw do
		local item = raw[i]
		if type(item) == "table" then
			local t = tonumber(item.t)
			local k = item.k
			local hold = tonumber(item.hold) or 0
			if t ~= nil and t == t and t ~= math.huge and t ~= -math.huge and type(k) == "string" and (#k == 1 or k == "Space" or k == "M1") then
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
		return true
	end
	local shift = os.clock() - maxT - 0.25
	for _, item in ipairs(clean) do
		item.t += shift
	end
	events = clean
	active = {}
	return true
end

local function median(values: any)
	local n = #values
	if n == 0 then
		return nil
	end
	for i = 2, n do
		local v = values[i]
		local j = i - 1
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

local function newCounter()
	local counts = {}
	local timings = {
		m1Gap = {},
		jumpToM1 = {},
		upperS1 = {},
		upperS2 = {},
		downslamS3 = {},
	}
	return counts, timings
end

local function nextEventAfter(source: any, startIndex: any, accepted: any, maxGap: any)
	for i = startIndex + 1, #source do
		local item = source[i]
		if item.t - source[startIndex].t > maxGap then
			break
		end
		if accepted[item.k] then
			return item
		end
	end
	return nil
end

local function nextEventOfKey(source: any, startIndex: any, key: any, maxGap: any)
	for i = startIndex + 1, #source do
		local item = source[i]
		if item.t - source[startIndex].t > maxGap then
			break
		end
		if item.k == key then
			return item
		end
	end
	return nil
end

local function heldAt(source: any, key: any, at: any)
	for i = #source, 1, -1 do
		local item = source[i]
		if item.t > at + 0.03 then
			continue
		end
		if item.t < at - 0.7 then
			break
		end
		if item.k == key then
			local hold = tonumber(item.hold) or 0
			if at <= item.t + math.max(hold, 0.0) + 0.04 then
				return true
			end
		end
	end
	return false
end

local function spacePressFor(source: any, m1Event: any)
	local best = nil
	for i = #source, 1, -1 do
		local item = source[i]
		if item.k == "Space" then
			local dt = m1Event.t - item.t
			if dt >= -0.015 and dt <= 0.62 then
				local hold = tonumber(item.hold) or 0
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

local function analyze()
	if not minedDirty and mined ~= nil then
		return mined
	end
	local counts, timings = newCounter()
	local minSamples = minSamplesValue()
	local m1Events = {}
	local eventIndex = {}
	for i, item in ipairs(events) do
		eventIndex[item] = i
		if item.k == "M1" then
			m1Events[#m1Events + 1] = item
		end
	end
	for i = 2, #m1Events do
		local gap = m1Events[i].t - m1Events[i - 1].t
		if gap >= 0.06 and gap <= 0.7 then
			timings.m1Gap[#timings.m1Gap + 1] = gap
		end
	end
	local runs = {}
	local current = nil
	for _, item in ipairs(m1Events) do
		if current == nil or item.t - current[#current].t > 0.78 then
			current = {}
			runs[#runs + 1] = current
		end
		current[#current + 1] = item
	end
	local exact = {
		s1 = function(x: any) return x.k == "1" end,
		s2 = function(x: any) return x.k == "2" end,
		s3 = function(x: any) return x.k == "3" end,
		anySkill = function(x: any) return x.k == "1" or x.k == "2" or x.k == "3" or x.k == "4" end,
	}
	for _, run in ipairs(runs) do
		local special = {}
		local specialDown = {}
		local plainCount = 0
		for index, m1 in ipairs(run) do
			local startIdx = eventIndex[m1]
			local sp = startIdx and spacePressFor(events, m1) or nil
			local isFourth = index >= 4
			if isFourth and sp ~= nil then
				special[index] = true
				local sHeld = heldAt(events, "S", m1.t)
				local jumpDelay = m1.t - sp.t
				if jumpDelay >= 0.015 and jumpDelay <= 0.2 then
					timings.jumpToM1[#timings.jumpToM1 + 1] = jumpDelay
				end
				local nextSkill = startIdx and nextEventAfter(events, startIdx, exact.anySkill, 1.0) or nil
				local next3 = startIdx and nextEventOfKey(events, startIdx, "3", 1.0) or nil
				local isDown = sHeld or (nextSkill ~= nil and nextSkill.k == "3")
				if isDown then
					specialDown[index] = true
					if next3 ~= nil then
						counts.downslam_3 = (counts.downslam_3 or 0) + 1
						timings.downslamS3[#timings.downslamS3 + 1] = next3.t - m1.t
					end
				else
					local s1 = nextEventOfKey(events, startIdx, "1", 0.95)
					local s2 = nextEventOfKey(events, startIdx, "2", 0.95)
					if s1 ~= nil then
						if s2 == nil or s2.t >= s1.t then
							counts.uppercut_1 = (counts.uppercut_1 or 0) + 1
							timings.upperS1[#timings.upperS1 + 1] = s1.t - m1.t
							local s2Later = nextEventOfKey(events, startIdx, "2", 1.75)
							if s2Later ~= nil and s2Later.t > s1.t + 0.08 then
								counts.upper_1_2 = (counts.upper_1_2 or 0) + 1
							end
						end
					elseif s2 ~= nil then
						counts.uppercut_2 = (counts.uppercut_2 or 0) + 1
						timings.upperS2[#timings.upperS2 + 1] = s2.t - m1.t
					end
				end
			elseif not special[index] then
				plainCount += 1
			end
		end
		for index, m1 in ipairs(run) do
			if special[index] or specialDown[index] then
				continue
			end
			local startIdx = eventIndex[m1]
			if startIdx == nil then
				continue
			end
			local nextSkill = nextEventAfter(events, startIdx, exact.anySkill, 0.75)
			if nextSkill ~= nil and run[index + 1] == nil then
				if nextSkill.k == "1" and plainCount >= 3 then
					counts.m1_3_1 = (counts.m1_3_1 or 0) + 1
				elseif nextSkill.k == "3" and plainCount >= 3 then
					counts.m1_3_grasp = (counts.m1_3_grasp or 0) + 1
				elseif nextSkill.k == "2" and plainCount >= 2 then
					counts.m1_2_2 = (counts.m1_2_2 or 0) + 1
				end
			end
		end
		local hasSpecial = false
		for _ in pairs(special) do
			hasSpecial = true
			break
		end
		if plainCount >= 4 then
			counts.m1_four = (counts.m1_four or 0) + math.floor(plainCount / 4)
		elseif plainCount == 3 and not hasSpecial then
			local last = run[#run]
			local nextSkill = nil
			local lastIdx = eventIndex[last]
			if lastIdx ~= nil then
				nextSkill = nextEventAfter(events, lastIdx, exact.anySkill, 0.75)
			end
			if nextSkill == nil then
				counts.m1_chain_3 = (counts.m1_chain_3 or 0) + 1
			end
		end
	end
	local recentActionAt = -99
	for index, item in ipairs(events) do
		if item.k == "M1" or item.k == "1" or item.k == "2" or item.k == "3" or item.k == "4" or item.k == "Space" then
			recentActionAt = item.t
		elseif item.k == "Q" then
			local forward = heldAt(events, "W", item.t)
			local side = heldAt(events, "A", item.t) or heldAt(events, "D", item.t)
			local back = heldAt(events, "S", item.t)
			if forward then
				counts.ker_dash = (counts.ker_dash or 0) + 1
			elseif side or back then
				if item.t - recentActionAt <= 1.25 then
					counts.hook_dash = (counts.hook_dash or 0) + 1
				else
					counts.side_evade = (counts.side_evade or 0) + 1
				end
			end
		elseif item.k == "4" then
			counts.counter_prey = (counts.counter_prey or 0) + 1
		end
		if item.k == "G" or item.k == "R" then
			recentActionAt = item.t
		end
	end
	local result = { counts = counts, timings = {} }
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
	local result = analyze()
	return table.clone(result.timings)
end

function Recorder.planBonus(planId: any)
	if type(planId) ~= "string" then
		return 0
	end
	local result = analyze()
	local count = tonumber(result.counts[planId]) or 0
	local minSamples = minSamplesValue()
	if count < minSamples then
		return 0
	end
	local fullAt = math.max(minSamples + 1, minSamples * 2)
	return math.clamp(count / fullAt, 0, 1)
end

function Recorder.getPatterns()
	local result = analyze()
	local out = {}
	for _, id in ipairs(PATTERN_IDS) do
		local count = tonumber(result.counts[id]) or 0
		if count > 0 then
			out[id] = count
		end
	end
	return out
end

function Recorder.save()
	if saving then
		return false
	end
	saving = true
	local writeFn = fsFunction("writefile")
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
	local makeFn = fsFunction("makefolder")
	if makeFn ~= nil then
		pcall(makeFn, FOLDER)
	end
	local okWrite = pcall(writeFn, SAVE_PATH, encoded)
	if okWrite then
		dirty = false
		lastSaveAt = os.clock()
	end
	saving = false
	return okWrite == true
end

function Recorder.load()
	local decoded = readSave()
	if decoded == nil then
		return false
	end
	local ok = sanitizeLoaded(decoded)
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
	return Recorder.save()
end

Recorder.reset = Recorder.clear

function Recorder.getStats()
	local result = analyze()
	local minSamples = minSamplesValue()
	local patternCount = 0
	local sampleCount = 0
	for _, id in ipairs(PATTERN_IDS) do
		local count = tonumber(result.counts[id]) or 0
		if count >= minSamples then
			patternCount += 1
		end
		sampleCount += count
	end
	local timingCount = 0
	for _ in pairs(result.timings) do
		timingCount += 1
	end
	local cfg = CONFIG.Recorder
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

function Recorder.setEnabled(value: any)
	local on = value == true
	if CONFIG.Recorder == nil then
		CONFIG.Recorder = { Enabled = false, MaxEvents = DEFAULT_MAX_EVENTS, MinSamples = DEFAULT_MIN_SAMPLES }
	end
	CONFIG.Recorder.Enabled = on
	if not on then
		active = {}
	end
	return on
end

function Recorder.isEnabled()
	local cfg = CONFIG.Recorder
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
		local now = os.clock()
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
local Human = SSF.Humanize

local running = false
local generation = 0
local pendingReactions = {}
local blockedAttacker: any = nil
local observedEnabled = false
local syncConnection: RBXScriptConnection? = nil
local stats = {
    blocks = 0,
    reactions = 0,
    lastReactionMs = 0,
    lastKind = "none",
}


local NETWORK_FLAGS = {
    {name = "S2PhysicsSenderRate", value = "2147483647", default = nil :: string?},
    {name = "DataSenderRate", value = "240", default = nil :: string?},
    {name = "PhysicsSenderMaxBandwidthBps", value = "2147483647", default = nil :: string?},
}

for _, flag in NETWORK_FLAGS do
    local read, current = pcall(getfflag, flag.name)
    flag.default = read and current ~= nil and tostring(current) or nil
end


local lastPing = 0
local pingItem: any = (Stats :: any).PerformanceStats and (Stats :: any).PerformanceStats.Ping

local function pingMilliseconds()
    if pingItem then
        local read, value = pcall(pingItem.GetValue, pingItem)
        if read then
            lastPing = tonumber(value) or lastPing
        end
    end
    return lastPing
end

pingMilliseconds()

local function flat(vector: any)
    return Vector3.new(vector.X, 0, vector.Z)
end

local function rootOf(character: any)
    return character and character:FindFirstChild("HumanoidRootPart")
end


local MARGIN = 0
local HOLD_PADDING = 0.1
local OPEN_PADDING = 0.08
local LAG = 0.1
local COUNTER_TURN = 0.35
local AIM_LEAD_JITTER = 0.04


local moveData = {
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

    lethalWhirlwindStream = {
        animation = "rbxassetid://12296882427",
        followUp = "rbxassetid://12296113986",
        length = 0.683,
        windup = 0.450,
        forward = 9.0,
        side = 4.6,
        settle = 0.2,
        cap = 2.8,
    },

    bindingCloth = {
        animation = "rbxassetid://125955606488863",
        followUp = "rbxassetid://95034083206292",
        length = 1.133,
        windup = 0.400,
        forward = 11.3,
        side = 4.95,
        settle = 0.2,
        cap = 1.3,
    },
    dashAssist = {window = 0.6, close = 28},

    closeSnap = {extra = 6, angle = 135},

    dashAnimations = {["rbxassetid://10479335397"] = true},

    sameMovesAs = {Monster = "Hunter"},

    boxes = {
        forward = 7.5,
        side = 4.42,
        characters = {
            Bald = {back = 1.48},
            Hunter = {back = 1.46},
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
        Hunter = {
            {animation = "rbxassetid://13532562418", length = 0.533, windup = 0.182},
            {animation = "rbxassetid://13532600125", length = 0.456, windup = 0.166},
            {animation = "rbxassetid://13532604085", length = 0.678, windup = 0.216},
            {animation = "rbxassetid://13294471966", length = 0.911, windup = 0.280},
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


local moves = {}
local byAnimation = {}

local function addMove(move: any)
    byAnimation[move.animation] = move
end

local function boxFor(character: any, weapon: any, number: any)
    local entry = moveData.boxes.characters[character]
    entry = weapon and entry[weapon] or entry
    return {
        forward = entry.forwardByNumber and entry.forwardByNumber[number] or moveData.boxes.forward,
        back = entry.back,
        side = moveData.boxes.side,
    }
end

for character, entries in moveData.characters do
    local counts = {}
    for _, entry in entries do
        local weapon = entry.weapon or ""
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

local function widestBack()
    local widest = 0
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

addMove({
    kind = "lethalWhirlwindStream",
    character = "Hunter",
    animation = moveData.lethalWhirlwindStream.animation,
    windup = moveData.lethalWhirlwindStream.windup,
    hold = moveData.lethalWhirlwindStream.cap,
    box = {
        forward = moveData.lethalWhirlwindStream.forward,
        back = moveData.boxes.characters.Hunter.back,
        side = moveData.lethalWhirlwindStream.side,
    },
    stream = moveData.lethalWhirlwindStream,
})

addMove({
    kind = "bindingCloth",
    character = "Monster",
    animation = moveData.bindingCloth.animation,
    windup = moveData.bindingCloth.windup,
    hold = moveData.bindingCloth.cap,
    box = {
        forward = moveData.bindingCloth.forward,
        back = moveData.boxes.characters.Hunter.back,
        side = moveData.bindingCloth.side,
    },
    cloth = moveData.bindingCloth,
})

function moves.find(animation: any)
    return byAnimation[animation]
end


local BLOCK_KEY = Enum.KeyCode.F

local block = {} :: {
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
local pressed = false
local releaseAt = 0
local blockConnection: RBXScriptConnection? = nil

local actionCheck: any = nil
do
    local module = ReplicatedStorage:FindFirstChild("ActionCheck")
    local loaded = module and select(2, pcall(require, module))
    if type(loaded) == "table" and type(loaded.Check) == "function" then
        actionCheck = loaded
    end
end

local function communicate()
    local character = LocalPlayer.Character
    return character and character:FindFirstChild("Communicate")
end

local function userHoldsBlock()
    return UserInputService:IsKeyDown(BLOCK_KEY) and not UserInputService:GetFocusedTextBox()
end

local function canAct(character: any)
    if not actionCheck then
        return true
    end
    local ok = false
    local allowed: any = nil
    task.spawn(function()
        ok, allowed = pcall(actionCheck.Check, actionCheck, character, {"Block"})
    end)
    return not ok or (allowed ~= nil and allowed ~= false)
end

block.canBlock = canAct

local function canRetry(character: any)
    if not character then
        return false
    end
    if character:GetAttribute("Blocking") or userHoldsBlock() then
        return false
    end
    return canAct(character)
end

local function press(remote: any, retry: any)
    remote:FireServer({Tick = 1, Goal = "KeyPress", Key = BLOCK_KEY, MousePos = Mouse.Hit})
    if block.onPress then
        block.onPress(retry)
    end
end

local function releaseKey()
    pressed = false
    if userHoldsBlock() then
        return false
    end
    local remote = communicate()
    if remote then
        remote:FireServer({Goal = "KeyRelease", Key = BLOCK_KEY, Tick = 1})
    end
    return true
end

function block.hold(seconds: any)
    if not running or not CONFIG.AutoBlock.Enabled then
        return false
    end
    local remote = communicate()
    local character = LocalPlayer.Character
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

local function endBlock(reacted: any)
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

local function onBlockHeartbeat()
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
    local remote = communicate()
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


local HITBOX_PREFIX = "Hitbox_"
local MOTION_WINDOW = 0.12
local MOTION_KEEP = 0.4
local MIN_SPAN = 0.03
local MAX_TURN_RATE = 8
local MAX_TURN = 1.5

local Live = Workspace:WaitForChild("Live")

local threats = {}
local threatConnections = {}
local pendingThreats = {}
local threatHandlers: any = nil
local threatsActive = false
local threatEpoch = 0
local watcherConnections = {}
local watcherTokens = {}

local function connectThreat(signal: any, callback: any)
    local connection = signal:Connect(callback)
    if not threatsActive then
        connection:Disconnect()
        return
    end
    table.insert(threatConnections, connection)
end

local function watcherAlive(character: any, epoch: any, token: any)
    return epoch == threatEpoch and threatsActive and watcherTokens[character] == token and character.Parent ~= nil
end

local function dropWatcher(character: any)
    watcherTokens[character] = nil
    local connections = watcherConnections[character]
    if connections then
        watcherConnections[character] = nil
        for _, connection in connections do
            connection:Disconnect()
        end
    end
end

local function connectWatcher(character: any, epoch: any, token: any, signal: any, callback: any)
    if not watcherAlive(character, epoch, token) then
        return
    end
    local connection = signal:Connect(callback)
    if not watcherAlive(character, epoch, token) then
        connection:Disconnect()
        return
    end
    local connections = watcherConnections[character]
    if not connections then
        connections = {}
        watcherConnections[character] = connections
    end
    table.insert(connections, connection)
end

local motion = {}
local dashAt = {}
local dashSource = {}
local decisions = {}

local FORWARD_DASH_ATTRIBUTE = "JustForwardDashed"

local function isDashAttribute(name: any)
    return name == FORWARD_DASH_ATTRIBUTE
end

local function frameYaw(frame: any)
    local look = frame.LookVector
    return math.atan2(-look.X, -look.Z)
end

local function wrapAngle(angle: any)
    return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function trackMotion()
    if not threatsActive then
        return
    end
    local now = os.clock()
    for _, model in Live:GetChildren() do
        local root = rootOf(model)
        if root then
            local history = motion[model]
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

local function estimateMotion(model: any, now: any)
    local history = motion[model]
    local newest = history and history[#history]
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
    local span = oldest and newest.t - oldest.t or 0
    if span < MIN_SPAN then
        return Vector3.zero, 0
    end
    local velocity = flat(newest.position - oldest.position) / span
    local turn = wrapAngle(newest.yaw - oldest.yaw) / span
    return velocity, math.clamp(turn, -MAX_TURN_RATE, MAX_TURN_RATE)
end

local function fasterOf(measured: any, reported: any)
    return reported.Magnitude > measured.Magnitude and reported or measured
end

local function predictFrame(root: any, velocity: any, turn: any, horizon: any)
    local angle = math.clamp(turn * horizon, -MAX_TURN, MAX_TURN)
    return CFrame.new(root.Position + velocity * horizon) * CFrame.Angles(0, angle, 0) * root.CFrame.Rotation
end

local function inRange(minePosition: any, theirPosition: any, box: any)
    return (minePosition - theirPosition).Magnitude <= box.forward + MARGIN
end

local function insideBox(frame: any, position: any, box: any)
    local offset = frame:PointToObjectSpace(position)
    local forward = -offset.Z
    return forward >= -box.back and forward <= box.forward + MARGIN and math.abs(offset.X) <= box.side + MARGIN / 2
end

local function inReachBox(character: any, frame: any, shift: any, box: any)
    local found = false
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

local function reaches(character: any, frame: any, shift: any, box: any)
    if CONFIG.AutoBlock.facingCheck then
        return inReachBox(character, frame, shift, box)
    end
    return inRange(rootOf(character).Position + shift, frame.Position, box)
end

local function inDashLane(distance: any, dash: any)
    return distance >= dash.forwardMin and distance <= dash.forwardMax + MARGIN
end

local function facesToward(frame: any, from: any, target: any, limit: any)
    local look = flat(frame.LookVector)
    local offset = flat(target - from)
    if offset.Magnitude < 0.1 or look.Magnitude < 0.1 then
        return true
    end
    return look.Unit:Dot(offset.Unit) >= math.cos(limit)
end

local function dashFacesMe(threat: any, mine: any, theirs: any, now: any)
    local limit = math.rad(threat.move.dash.facing)
    if facesToward(theirs.CFrame, theirs.Position, mine.Position, limit) then
        return true
    end
    local horizon = math.max(threat.hitAt - now, 0) + LAG
    local velocity, turn = estimateMotion(threat.character, now)
    velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
    local predicted = predictFrame(theirs, velocity, turn, horizon)
    return facesToward(predicted, predicted.Position, mine.Position + flat(mine.AssemblyLinearVelocity) * horizon, limit)
end

local function inCloseSnap(mine: any, theirs: any, box: any)
    local offset = flat(mine.Position - theirs.Position)
    if offset.Magnitude > box.forward + moveData.closeSnap.extra + MARGIN then
        return false
    end
    return facesToward(theirs.CFrame, theirs.Position, mine.Position, math.rad(moveData.closeSnap.angle))
end

local function resolve(threat: any)
    local now = os.clock()
    local mine, theirs = rootOf(LocalPlayer.Character), rootOf(threat.character)
    local facingCheck = CONFIG.AutoBlock.facingCheck
    if threat.move.dash then
        if mine and theirs then
            local distance = flat(mine.Position - theirs.Position).Magnitude
            if inDashLane(distance, threat.move.dash) and (not facingCheck or dashFacesMe(threat, mine, theirs, now)) then
                threatHandlers.onThreat(threat.character, threat.move, threat.hitAt, threat.endsAt, threat.track)
                return true
            end
        end
        return now >= threat.expires
    end
    if mine and theirs then
        local horizon = math.max(threat.hitAt - now, 0) + LAG
        local velocity, turn = estimateMotion(threat.character, now)
        velocity = fasterOf(velocity, flat(theirs.AssemblyLinearVelocity))
        local shift = flat(mine.AssemblyLinearVelocity) * horizon
        local dashed = dashAt[threat.character]
        local box = threat.move.box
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

local KIND_FLAGS = {
    m1 = "blockM1",
    dash = "blockDash",
    consecutivePunches = "blockConsecutivePunches",
    lethalWhirlwindStream = "blockLethalWhirlwindStream",
    bindingCloth = "blockBindingCloth",
}

local function openDecision(character: any, move: any, track: any)
    local c: any = CONFIG.AutoBlock
    if not (threatsActive and c.Enabled) then
        return
    end
    if not c[KIND_FLAGS[move.kind]] then
        return
    end
    local now = os.clock()
    local playing = track.Speed > 0 and track.Length / track.Speed or track.Length
    local threat = {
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

local function resolvePending()
    if not threatsActive then
        return
    end
    for index = #pendingThreats, 1, -1 do
        if resolve(pendingThreats[index]) then
            table.remove(pendingThreats, index)
        end
    end
end

local function watchAttacker(character: any, epoch: any, token: any)
    connectWatcher(character, epoch, token, character.AttributeChanged, function(name: any)
        if watcherAlive(character, epoch, token) and isDashAttribute(name) then
            dashAt[character] = os.clock()
            dashSource[character] = name
        end
    end)
    local humanoid = character:WaitForChild("Humanoid", 5)
    if not watcherAlive(character, epoch, token) then
        return
    end
    local animator = humanoid and humanoid:WaitForChild("Animator", 5)
    if not (animator and watcherAlive(character, epoch, token)) then
        return
    end
    connectWatcher(character, epoch, token, animator.AnimationPlayed, function(track: any)
        if not watcherAlive(character, epoch, token) then
            return
        end
        local animation = track.Animation.AnimationId
        if moveData.dashAnimations[animation] then
            dashAt[character] = os.clock()
            dashSource[character] = animation
        end
        local move = moves.find(animation)
        if move then
            openDecision(character, move, track)
        end
    end)
end

function threats.start(callbacks: any)
    threatHandlers = callbacks
    threatsActive = true
    threatEpoch += 1
    local epoch = threatEpoch
    local function consider(character: any)
        if character ~= LocalPlayer.Character and character:IsA("Model") then
            dropWatcher(character)
            local token = {}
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


local reaction = {}
local attributeConnection: RBXScriptConnection? = nil
local characterConnection: RBXScriptConnection? = nil

local function disconnectAttribute()
    if attributeConnection then
        attributeConnection:Disconnect()
        attributeConnection = nil
    end
end

local function watchReaction(character: any, onReaction: any)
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
local expiries = {}

function target.add(character: any, expires: any)
    expiries[character] = math.max(expiries[character] or 0, expires)
end

function target.current()
    local mine = rootOf(LocalPlayer.Character)
    local now = os.clock()
    local nearest, nearestDistance
    for attacker, expires in expiries do
        local root = attacker.Parent and attacker:FindFirstChild("HumanoidRootPart")
        if expires <= now or not root then
            expiries[attacker] = nil
        elseif mine then
            local distance = (root.Position - mine.Position).Magnitude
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


local BINDING = "M1AutoBlockRotate"
local PRIORITY = Enum.RenderPriority.Camera.Value - 1
local MIN_OFFSET = 0.1
local MIN_LEAD = 0.1
local MAX_LEAD = 1
local MAX_SHIFT_RATIO = 0.5
local GYRO_TORQUE = 1e9
local GYRO_STIFFNESS = 2e6
local GYRO_DAMPING = 2e3

local rotate: any = {methods = {"BodyGyro", "Camera"}}
local constructors = {}
local rotateEnabled, selectedMethod = false, rotate.methods[1]
local session
local controllers

local function yawOf(direction: any)
    return math.atan2(-direction.X, -direction.Z)
end

local function isCameraInput(object: any)
    return type(rawget(object, "getRotation")) == "function" and type(rawget(object, "getZoomDelta")) == "function"
end

local function isCameraModule(object: any)
    return rawget(object, "activeMouseLockController") ~= nil and rawget(object, "cameraTypeChangedConn") ~= nil
end

local function findCameraControllers()
    local found = {} :: {input: any, module: any}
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

local function predictedPosition(aim: any)
    local lead = math.clamp(pingMilliseconds() / 1000, MIN_LEAD, MAX_LEAD) + LAG
    if CONFIG.AutoBlock.Humanize then
        lead = math.max(MIN_LEAD, lead + Human.jitter(AIM_LEAD_JITTER))
    end
    local velocity = fasterOf((estimateMotion(aim.Parent, os.clock())), flat(aim.AssemblyLinearVelocity))
    local shift = velocity * lead
    local mine = rootOf(LocalPlayer.Character)
    if mine then
        local limit = flat(aim.Position - mine.Position).Magnitude * MAX_SHIFT_RATIO
        if shift.Magnitude > limit then
            shift = shift.Unit * limit
        end
    end
    return aim.Position + shift
end

local function steering(character: any)
    local root = rootOf(character)
    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
    if root and humanoid and not character:FindFirstChild("Ragdoll") then
        return root, humanoid
    end
    return nil
end

local function newAutoRotateLock()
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
    local gyro = Instance.new("BodyGyro")
    gyro.Name = "M1AutoBlockGyro"
    gyro.MaxTorque = Vector3.new(0, GYRO_TORQUE, 0)
    gyro.P = GYRO_STIFFNESS
    gyro.D = GYRO_DAMPING
    local autoRotate = newAutoRotateLock()
    local heldRoot, heldRotation, beforePhysics

    local function idle()
        heldRoot, heldRotation = nil, nil
        if beforePhysics then
            beforePhysics:Disconnect()
            beforePhysics = nil
        end
        autoRotate.release()
        gyro.Parent = nil
    end

    local function holdHeading(root: any, heading: any)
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
            local offset = root and aim and flat(predictedPosition(aim) - root.Position)
            if not (offset and offset.Magnitude > MIN_OFFSET) then
                idle()
                return
            end
            autoRotate.hold(humanoid)
            local heading = CFrame.lookAt(root.Position, root.Position + offset)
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
    local original = input and input.getRotation
    local pending, locking = Vector2.zero, false

    local function hook(...)
        local rotation = original(...)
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

    local hooked = input and pcall(function()
        input.getRotation = hook
    end)

    local engaged, seenLocked, stopped = false, false, false

    local function shiftlockOn()
        return UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter
    end

    local function toggleMouseLock()
        local controller = module and module.activeMouseLockController
        if type(controller) == "table" and not controller:GetIsMouseLocked() then
            controller:OnMouseLockToggled()
        end
    end

    local function holdShiftlock()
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

    local function drop()
        locking = false
        pending = Vector2.zero
    end

    local function idle()
        engaged, seenLocked, stopped = false, false, false
        drop()
    end

    local function aimCamera(camera: any, origin: any, point: any)
        local wanted = flat(point - origin)
        if wanted.Magnitude < MIN_OFFSET then
            return
        end
        local turn = wrapAngle(yawOf(wanted) - yawOf(camera.CFrame.LookVector))
        if hooked then
            locking = true
            pending = Vector2.new(-turn, 0)
        else
            camera.CFrame = CFrame.new(camera.CFrame.Position) * CFrame.Angles(0, turn, 0) * camera.CFrame.Rotation
        end
    end

    return {
        step = function(character: any, aim: any)
            local camera = Workspace.CurrentCamera
            local root = steering(character)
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


local function stopSession()
    if session then
        RunService:UnbindFromRenderStep(BINDING)
        session.release()
        session = nil
    end
end

local function stepSession()
    if not running or not CONFIG.AutoBlock.Enabled or not CONFIG.AutoBlock.rotate then
        stopSession()
        return
    end
    if session then
        session.step(LocalPlayer.Character, target.current())
    end
end

local function startSession()
    stopSession()
    local c = CONFIG.AutoBlock
    if not (running and c.Enabled and c.rotate and rotateEnabled) then
        return
    end
    local construct = constructors[selectedMethod]
    if not construct then
        return
    end
    session = construct()
    RunService:BindToRenderStep(BINDING, PRIORITY, stepSession)
end

function rotate.face(character: any, expires: any)
    local c = CONFIG.AutoBlock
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
local applied = false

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


local function aliveCharacter()
    local character = LocalPlayer.Character
    if not character or not character.Parent then
        return nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid and humanoid.Health <= 0 then
        return nil
    end
    return character
end

local autoM1 = {}

function autoM1.remember(attacker: any)
    blockedAttacker = attacker
end

local function counterRange()
    local c = CONFIG.AutoBlock
    local a = tonumber(c.CounterDelayMin) or 0
    local b = tonumber(c.CounterDelayMax) or 0
    local lo, hi = math.min(a, b), math.max(a, b)
    return math.max(lo, 0), math.max(hi, 0)
end

function autoM1.react()
    local attacker = blockedAttacker
    blockedAttacker = nil
    local c = CONFIG.AutoBlock
    if not (running and c.Enabled and c.autoM1 and attacker) then
        return
    end
    local brainMod = rawget(SSF, "Brain")
    if type(brainMod) == "table" and type(brainMod.isBusy) == "function" and brainMod.isBusy() then
        return
    end
    local owner = aliveCharacter()
    if not owner then
        return
    end
    local token = generation
    local lo, hi = counterRange()
    local delay = c.Humanize and Human.range(lo, hi) or 0
    task.delay(delay, function()
        if token ~= generation or not running then
            return
        end
        local cc = CONFIG.AutoBlock
        if not (cc.Enabled and cc.autoM1) then
            return
        end
        local brainNow = rawget(SSF, "Brain")
        if type(brainNow) == "table" and type(brainNow.isBusy) == "function" and brainNow.isBusy() then
            return
        end
        if LocalPlayer.Character ~= owner or not owner.Parent then
            return
        end
        local ownerHumanoid = owner:FindFirstChildOfClass("Humanoid")
        if ownerHumanoid and ownerHumanoid.Health <= 0 then
            return
        end
        if not attacker.Parent then
            return
        end
        local attackerHumanoid = attacker:FindFirstChildOfClass("Humanoid")
        if attackerHumanoid and attackerHumanoid.Health <= 0 then
            return
        end
        local remote = communicate()
        if not remote then
            return
        end
        local turned, failure = pcall(rotate.face, attacker, os.clock() + COUNTER_TURN)
        if not turned then
            warn("AutoBlock: counter rotation failed (" .. tostring(failure) .. ")")
        end
        remote:FireServer({Tick = 1, Goal = "LeftClick", MousePos = Mouse.Hit})
        local hold = cc.Humanize and Human.range(0.06, 0.12) or 0.08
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
            local humanoid = owner:FindFirstChildOfClass("Humanoid")
            if humanoid and humanoid.Health <= 0 then
                return
            end
            local current = communicate()
            if current then
                current:FireServer({Tick = 1, Goal = "LeftClickRelease"})
            end
        end)
    end)
end


local INTERRUPT_TOLERANCE = 0.08
local interrupts = {}
local holds = {}
local holdConnections = {}

local function dropHold(token: any)
    holds[token] = nil
    local connection = holdConnections[token]
    if connection then
        holdConnections[token] = nil
        connection:Disconnect()
    end
end

local function pruneHolds(now: any)
    for token, endsAt in holds do
        if endsAt <= now then
            dropHold(token)
        end
    end
end

local function holdsRemain()
    local now = os.clock()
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
    local token = {}
    holds[token] = endsAt
    local startedAt = os.clock()
    local expected = track.Length / math.max(track.Speed, 0.01)
    local gen = generation
    local connection = track.Stopped:Once(function()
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


local consecutivePunches = {}
local followers = {}

function consecutivePunches.unfollow(character: any)
    local connections = followers[character]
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
    local connections = {}
    followers[character] = connections
    local gen = generation
    local function finish()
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


local lethalWhirlwindStream = {}
local streamFollowers = {}

function lethalWhirlwindStream.unfollow(character: any)
    local connections = streamFollowers[character]
    if not connections then
        return
    end
    streamFollowers[character] = nil
    for _, connection in connections do
        connection:Disconnect()
    end
end

function lethalWhirlwindStream.follow(character: any, stream: any, track: any, lifetime: any)
    lethalWhirlwindStream.unfollow(character)
    local connections = {}
    streamFollowers[character] = connections
    local gen = generation
    local started = false
    local function finish()
        if gen ~= generation or streamFollowers[character] ~= connections then
            return
        end
        lethalWhirlwindStream.unfollow(character)
        rotate.release(character)
        block.release()
    end
    local function followUp(sequel: any)
        started = true
        table.insert(connections, sequel.Stopped:Once(function()
            task.delay(stream.settle, finish)
        end))
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, playing in animator:GetPlayingAnimationTracks() do
            if playing.Animation.AnimationId == stream.followUp then
                followUp(playing)
            end
        end
        table.insert(connections, animator.AnimationPlayed:Connect(function(played: any)
            if played.Animation.AnimationId == stream.followUp then
                followUp(played)
            end
        end))
    end
    table.insert(connections, track.Stopped:Once(function()
        task.delay(stream.settle, function()
            if not started then
                finish()
            end
        end)
    end))
    task.delay(lifetime + HOLD_PADDING, function()
        if gen == generation and streamFollowers[character] == connections then
            lethalWhirlwindStream.unfollow(character)
        end
    end)
end

function lethalWhirlwindStream.stop()
    for character in streamFollowers do
        rotate.release(character)
        lethalWhirlwindStream.unfollow(character)
    end
end


local bindingCloth = {}
local clothFollowers = {}

function bindingCloth.unfollow(character: any)
    local connections = clothFollowers[character]
    if not connections then
        return
    end
    clothFollowers[character] = nil
    for _, connection in connections do
        connection:Disconnect()
    end
end

function bindingCloth.follow(character: any, cloth: any, track: any, lifetime: any)
    bindingCloth.unfollow(character)
    local connections = {}
    clothFollowers[character] = connections
    local gen = generation
    local grabbed = false
    local function finish(counter: any)
        if gen ~= generation or clothFollowers[character] ~= connections then
            return
        end
        bindingCloth.unfollow(character)
        rotate.release(character)
        if counter then
            block.release()
        else
            block.cancel()
        end
    end
    local function onGrab()
        grabbed = true
        finish(false)
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
    if animator then
        for _, playing in animator:GetPlayingAnimationTracks() do
            if playing.Animation.AnimationId == cloth.followUp then
                onGrab()
                return
            end
        end
        table.insert(connections, animator.AnimationPlayed:Connect(function(played: any)
            if played.Animation.AnimationId == cloth.followUp then
                onGrab()
            end
        end))
    end
    table.insert(connections, track.Stopped:Once(function()
        task.delay(cloth.settle, function()
            if not grabbed then
                finish(true)
            end
        end)
    end))
    task.delay(lifetime + HOLD_PADDING, function()
        if gen == generation and clothFollowers[character] == connections then
            bindingCloth.unfollow(character)
        end
    end)
end

function bindingCloth.stop()
    for character in clothFollowers do
        rotate.release(character)
        bindingCloth.unfollow(character)
    end
end


local function stopFollowers()
    consecutivePunches.stop()
    lethalWhirlwindStream.stop()
    bindingCloth.stop()
end

local function applyReaction(record: any)
    local character = record.character
    if pendingReactions[character] ~= record then
        return
    end
    pendingReactions[character] = nil
    if record.token ~= generation or not running then
        return
    end
    local c = CONFIG.AutoBlock
    if not c.Enabled then
        return
    end
    local me = aliveCharacter()
    if not me then
        return
    end
    local now = os.clock()
    local holdSeconds = record.endsAt - now
    if c.Humanize then
        local jitterAmount = math.max(tonumber(c.HoldJitter) or 0, 0)
        holdSeconds += Human.jitter(jitterAmount) + Human.range(0.01, 0.05)
    end
    holdSeconds = math.max(0.05, holdSeconds)
    local move = record.move
    local held = block.hold(holdSeconds)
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
    if move.stream then
        lethalWhirlwindStream.follow(character, move.stream, record.track, record.endsAt - now)
    end
    if move.cloth then
        bindingCloth.follow(character, move.cloth, record.track, record.endsAt - now)
    end
    if not (move.barrage or move.stream or move.cloth) then
        interrupts.watch(record.track, record.endsAt)
    end
    local hook = AutoBlock.onBlocked
    if held and hook then
        pcall(hook, character, move)
    end
end

local function onThreat(character: any, move: any, hitAt: any, endsAt: any, track: any)
    local c = CONFIG.AutoBlock
    if not (running and c.Enabled) then
        return
    end
    local me = aliveCharacter()
    if not me then
        return
    end
    if not block.canBlock(me) then
        return
    end
    local turned, failure = pcall(rotate.face, character, (move.dash or move.barrage or move.stream or move.cloth) and endsAt or hitAt + HOLD_PADDING)
    if not turned then
        warn("AutoBlock: rotation failed (" .. tostring(failure) .. ")")
    end
    if c.Humanize and Human.chance(c.MissChance) then
        return
    end
    local active = pendingReactions[character]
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
    local now = Human.now()
    local delay = 0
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
    local limit = math.max(0, hitAt - now - 0.015)
    if delay > limit then
        delay = limit
    end
    local record = {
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

local function onReaction()
    if not running or not CONFIG.AutoBlock.Enabled then
        return
    end
    if consecutivePunches.active() then
        return
    end
    lethalWhirlwindStream.stop()
    bindingCloth.stop()
    block.release()
end


local function suspend()
    generation += 1
    table.clear(pendingReactions)
    blockedAttacker = nil
    interrupts.clear()
    stopFollowers()
    block.cancel()
    rotate.setEnabled(false)
    physics.stop()
end

local function resolveRotateMethod(value: any)
    return constructors[value] and value or rotate.methods[1]
end

local function applyRuntimeState()
    if not running then
        return
    end
    local c = CONFIG.AutoBlock
    local enabled = c.Enabled and true or false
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
    local wantMethod = resolveRotateMethod(c.rotateMethod)
    if selectedMethod ~= wantMethod then
        rotate.setMethod(wantMethod)
    end
    local wantRotate = c.rotate and true or false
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
    local on = value and true or false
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

SSF.AutoBlock = AutoBlock
end

-- module: brain.luau
do
-- Brain: humanized fight intents, Hero Hunter move plans, contextual UCB1 learner
local Brain: any = {}

Brain.onUpdate = nil

local Humanizer = SSF.Humanize
local World = SSF.World
local Input = SSF.Input
local Recorder = SSF.Recorder

local FOLDER = "SigmaAndSkibidiFights"
local SAVE_PATH = FOLDER .. "/brain_v2.json"
local LEGACY_PATH = FOLDER .. "/brain_v1.json"
local DECISION_INTERVAL = 1 / 15
local UPDATE_INTERVAL = 0.52
local UNTRUSTED_BONUS = 0.05
local MAX_CONTEXTS = 256
local MAX_TRAIL = 8
local TAIL_WINDOW = 1.35
local STRIKE_RANGE = 5.6
local STRIKE_CLOSE = 4.7

local W = Enum.KeyCode.W
local A = Enum.KeyCode.A
local S = Enum.KeyCode.S
local D = Enum.KeyCode.D
local Q = Enum.KeyCode.Q
local FKEY = Enum.KeyCode.F
local SPACE = Enum.KeyCode.Space

local MOVE_SET = {
	[W] = true,
	[A] = true,
	[S] = true,
	[D] = true,
}

local SKILL_KEYS = {
	FlowingWater = Enum.KeyCode.One,
	LethalWhirlwind = Enum.KeyCode.Two,
	HuntersGrasp = Enum.KeyCode.Three,
	PreysPeril = Enum.KeyCode.Four,
}

local DEFAULT_SKILL_CD = {
	FlowingWater = 17.0,
	LethalWhirlwind = 20.0,
	HuntersGrasp = 15.0,
	PreysPeril = 17.0,
}

local DEFAULT_FWD_CD = 5.0
local DEFAULT_SIDE_CD = 2.0

local ATTACK_ROLES = {
	m1 = true,
	combo = true,
	skill = true,
	dash = true,
	counter = true,
	punish = true,
}

local function flat(vector: any)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function wrapAngle(angle: any)
	return (angle + math.pi) % (math.pi * 2) - math.pi
end

local function nowFn()
	if Humanizer ~= nil and Humanizer.now ~= nil then
		return Humanizer.now()
	end
	return os.clock()
end

local function humanizeOn()
	local brainCfg = CONFIG.Brain
	return brainCfg == nil or brainCfg.Humanize ~= false
end

local function hRange(a: any, b: any)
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

local function hHold(a: any, b: any)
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

local function hChance(p: any)
	if Humanizer ~= nil and humanizeOn() then
		return Humanizer.chance(p)
	end
	return math.random() < p
end

local function hRng()
	if Humanizer ~= nil and humanizeOn() then
		return Humanizer.rng()
	end
	return math.random()
end

local function distBucket(d: any)
	if d <= 5.5 then
		return "P"
	elseif d <= 9.5 then
		return "C"
	elseif d <= 18 then
		return "M"
	end
	return "F"
end

local function hpBucket(ratio: any)
	if ratio < 0.35 then
		return "L"
	elseif ratio < 0.7 then
		return "M"
	end
	return "H"
end

local function hpRatioOf(info: any)
	local ratio = tonumber(info.hpRatio)
	if ratio == nil then
		local hp = tonumber(info.health) or 0
		local mx = tonumber(info.maxHealth) or 0
		ratio = mx > 0 and (hp / mx) or 0
	end
	return math.clamp(ratio, 0, 1)
end

local function targetDistance(e: any)
	if e == nil then
		return 999
	end
	local d = tonumber(e.flatDistance)
	if d == nil then
		d = tonumber(e.distance)
	end
	if d == nil then
		return 999
	end
	return d
end

-- ---------------------------------------------------------------------------
-- Continuous movement / guard intent. Keys stay down across plan steps and
-- refresh on every heartbeat so movement never turns into key tapping.
-- ---------------------------------------------------------------------------
local desired = {}
local appliedMove = {}
local guardDesired = false
local guardApplied = false

local function applyIntent()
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
	if guardDesired then
		Input.keyDown(FKEY, 0.4)
		guardApplied = true
	elseif guardApplied then
		Input.keyUp(FKEY)
		guardApplied = false
	end
end

local function clearIntent(hardStop: any)
	table.clear(desired)
	guardDesired = false
	if hardStop then
		table.clear(appliedMove)
		guardApplied = false
		pcall(Input.stop)
		return
	end
	for code in pairs(appliedMove) do
		Input.keyUp(code)
	end
	table.clear(appliedMove)
	if guardApplied then
		Input.keyUp(FKEY)
		guardApplied = false
	end
end

local function camBasis()
	local look = Vector3.new(0, 0, -1)
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		local l = flat(camera.CFrame.LookVector)
		if l.Magnitude > 0.01 then
			look = l.Unit
		end
	end
	return look, Vector3.new(-look.Z, 0, look.X)
end

local function keysToward(worldDir: any, camLook: any, camRight: any)
	local keys = {}
	local d = flat(worldDir)
	if d.Magnitude < 0.01 then
		return { W }
	end
	d = d.Unit
	local f = d:Dot(camLook)
	local r = d:Dot(camRight)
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

-- ---------------------------------------------------------------------------
-- Stats, bandit storage, runtime
-- ---------------------------------------------------------------------------
local NUMERIC_STATS = {
	"fights", "wins", "losses", "kills", "deaths",
	"damageDealt", "damageTaken", "totalReward", "avgReward",
	"rewardCount", "lastReward", "updatedAt",
}

local function defaultStats()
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

local bandit = { contexts = {} }
local stats = defaultStats()
local state = { started = false, training = false, gen = 0 }
local rt = {
	runner = nil,
	active = nil,
	activeEntry = nil,
	trail = {},
	skillReadyAt = {},
	dashReadyAt = {},
	faceUntil = 0,
	decideAcc = 0,
	uiAcc = 0,
	nextDecisionAt = 0,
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
	autoRotateLock = nil,
}

if CONFIG.Brain.Training == nil then
	CONFIG.Brain.Training = false
end
state.training = CONFIG.Brain.Training == true

local dirty = false
local updatesSinceSave = 0
local heartbeatConn = nil
local renderConn = nil
local apm = nil
local lastApmLimit = nil

local function resetSession()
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
	rt.decideAcc = 0
	rt.nextDecisionAt = 0
	rt.sessionActive = false
	rt.activeEntry = nil
	rt.active = nil
	rt.trail = {}
	rt.skillReadyAt = {}
	rt.dashReadyAt = {}
	rt.faceUntil = 0
end

-- ---------------------------------------------------------------------------
-- Aim controller: human reaction lag, dead zone, capped turn rate, glances
-- ---------------------------------------------------------------------------
local HUMAN_AIM = {
	reactMin = 0.10,
	reactMax = 0.20,
	rootDead = 0.075,
	rootFocusDead = 0.028,
	rootRate = 3.4,
	rootFocusRate = 10.0,
	camDead = 0.06,
	camRate = 2.4,
	glanceChance = 0.5,
	accel = 10,
}

local aim = {
	character = nil,
	reactAt = 0,
	nextGlanceAt = 0,
	glance = 0,
	glanceUntil = 0,
	rootVel = 0,
	camVel = 0,
	lastRootDelta = 0,
	overshoot = 0,
	overshootUntil = 0,
}

-- ---------------------------------------------------------------------------
-- Actions and skills
-- ---------------------------------------------------------------------------
local function currentMoveset()
	local cfg = CONFIG.Fights and CONFIG.Fights.Moveset
	if type(cfg) == "string" and cfg ~= "" and cfg ~= "Auto" then
		return cfg
	end
	local ch = LocalPlayer.Character
	local style = ch and World.charStyle(ch) or "Unknown"
	local low = string.lower(tostring(style))
	if string.find(low, "hero", 1, true) or string.find(low, "garou", 1, true) or string.find(low, "hunter", 1, true) then
		return "HeroHunter"
	end
	return "Generic"
end

local function skillCooldownOf(name: any)
	local tableCfg = CONFIG.Fights and CONFIG.Fights.SkillCooldowns
	local value = type(tableCfg) == "table" and tonumber(tableCfg[name]) or nil
	return math.clamp(value or DEFAULT_SKILL_CD[name] or 15, 0.5, 90)
end

local function dashCooldownOf(slot: any)
	local f = CONFIG.Fights
	if slot == "Side" then
		return math.clamp(tonumber(f and f.SideDashCooldown) or DEFAULT_SIDE_CD, 0.2, 30)
	end
	return math.clamp(tonumber(f and f.ForwardDashCooldown) or DEFAULT_FWD_CD, 0.5, 30)
end

local function markSkillUsed(name: any)
	local now = nowFn()
	rt.skillReadyAt[name] = now + skillCooldownOf(name)
end

local function markDashUsed(slot: any)
	local now = nowFn()
	rt.dashReadyAt[slot] = now + dashCooldownOf(slot)
end

local function findRoot(character: any)
	if character == nil then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function findHumanoid(character: any)
	if character == nil then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function sampleEnemy()
	local ch = rt.lockCharacter
	if ch == nil or ch.Parent == nil then
		return nil
	end
	local root = findRoot(ch)
	local hum = findHumanoid(ch)
	if root == nil or hum == nil or hum.Health <= 0 then
		return nil
	end
	local myChar = LocalPlayer.Character
	local myRoot = findRoot(myChar)
	if myRoot == nil then
		return nil
	end
	local pos = root.Position
	local myPos = myRoot.Position
	local delta = flat(pos - myPos)
	local dist = delta.Magnitude
	local dir = dist > 0.01 and delta.Unit or Vector3.zero
	local vel = root.AssemblyLinearVelocity
	local look = flat(root.CFrame.LookVector)
	if look.Magnitude < 0.05 then
		look = -dir
	else
		look = look.Unit
	end
	local maxHealth = hum.MaxHealth
	local stateName = nil
	pcall(function()
		stateName = hum:GetState()
	end)
	local airborne = stateName == Enum.HumanoidStateType.Jumping or stateName == Enum.HumanoidStateType.Freefall
	return {
		character = ch,
		root = root,
		position = pos,
		flatDist = dist,
		dir = dir,
		velocity = Vector3.new(vel.X, 0, vel.Z),
		look = look,
		health = hum.Health,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and hum.Health / maxHealth or 0,
		airborne = airborne or (pos.Y - myPos.Y > 2.5),
		stunned = World.isStunned(ch),
		blocked = World.isBlocking(ch),
	}
end

local function sampleMe()
	local ch = LocalPlayer.Character
	if ch == nil or ch.Parent == nil then
		return nil
	end
	local root = findRoot(ch)
	local hum = findHumanoid(ch)
	if root == nil or hum == nil or hum.Health <= 0 then
		return nil
	end
	local stateName = nil
	pcall(function()
		stateName = hum:GetState()
	end)
	local airborne = stateName == Enum.HumanoidStateType.Jumping or stateName == Enum.HumanoidStateType.Freefall
	return {
		character = ch,
		root = root,
		humanoid = hum,
		position = root.Position,
		dir = flat(root.CFrame.LookVector),
		stunned = World.isStunned(ch),
		airborne = airborne,
	}
end

local function dirFlat(fromPos: any, toPos: any)
	local d = flat(toPos - fromPos)
	if d.Magnitude < 0.01 then
		return Vector3.zero
	end
	return d.Unit
end

-- ---------------------------------------------------------------------------
-- Plan definitions. Every plan drives the shared intent layer through ex.
-- ---------------------------------------------------------------------------
local PLANS: { any } = {}
local PLAN_BY_ID: { [string]: any } = {}

local function learnedTiming(name: any, minValue: any, maxValue: any)
	if CONFIG.Brain == nil or CONFIG.Brain.LearnFromMe ~= true then
		return nil
	end
	if Recorder == nil or type(Recorder.getTiming) ~= "function" then
		return nil
	end
	local ok, timing = pcall(Recorder.getTiming)
	if not ok or type(timing) ~= "table" then
		return nil
	end
	local value = tonumber(timing[name])
	if value == nil or value ~= value then
		return nil
	end
	return math.clamp(value, minValue, maxValue)
end

local function restoreAutoRotate()
	local lock = rt.autoRotateLock
	if lock == nil then
		return
	end
	rt.autoRotateLock = nil
	local hum = lock.humanoid
	if hum ~= nil then
		pcall(function()
			hum.AutoRotate = lock.previous
		end)
	end
end

local function lockAutoRotate()
	local me = sampleMe()
	local hum = me ~= nil and me.humanoid or nil
	if hum == nil then
		return
	end
	if rt.autoRotateLock ~= nil and rt.autoRotateLock.humanoid ~= hum then
		restoreAutoRotate()
	end
	if rt.autoRotateLock == nil then
		rt.autoRotateLock = { humanoid = hum, previous = hum.AutoRotate }
	end
	pcall(function()
		hum.AutoRotate = false
	end)
end

local function rotateToward(myChar: any, targetPos: any, maxTurn: any)
	if myChar == nil or targetPos == nil then
		return
	end
	pcall(World.rotateRootToward, myChar, targetPos, maxTurn or 6.0)
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		pcall(World.rotateCameraToward, camera, targetPos, maxTurn or 6.0)
	end
end

local function runApproach(guardUp: any, stopDist: any, timeout: any)
	return function(ex: any)
		local deadline = ex.now() + timeout
		while ex.now() < deadline do
			if ex.dead then
				return
			end
			local en = ex.enemy()
			local me = ex.me()
			if en == nil or me == nil then
				break
			end
			if en.flatDist <= stopDist or me.stunned then
				break
			end
			ex.setWorldDir(en.dir, guardUp)
			ex.wait(hRange(0.04, 0.07))
		end
		ex.stopMove()
	end
end

local function runStrafeGuard(ex: any)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	local dir = en.dir
	local side = Vector3.new(-dir.Z, 0, dir.X) * (hChance(0.5) and 1 or -1)
	local untilAt = ex.now() + hRange(0.28, 0.5)
	while ex.now() < untilAt do
		if ex.dead then
			return
		end
		local en2 = ex.enemy()
		if en2 == nil then
			break
		end
		if en2.flatDist <= 3.4 then
			break
		end
		ex.setWorldDir((side * 0.9 + en2.dir * 0.25).Unit, true)
		ex.wait(hRange(0.04, 0.07))
	end
	ex.stopMove()
end

local function runRetreatGuard(ex: any)
	local untilAt = ex.now() + hRange(0.32, 0.58)
	while ex.now() < untilAt do
		if ex.dead then
			return
		end
		local en = ex.enemy()
		if en == nil then
			break
		end
		if en.flatDist > 11 then
			break
		end
		ex.setWorldDir(-en.dir, true)
		ex.wait(hRange(0.04, 0.07))
	end
	ex.stopMove()
end

local function runBaitGuard(ex: any)
	local untilAt = ex.now() + hRange(0.42, 0.78)
	while ex.now() < untilAt do
		if ex.dead then
			return
		end
		local en = ex.enemy()
		if en == nil then
			break
		end
		if en.flatDist <= 4.0 then
			break
		end
		if en.flatDist <= 5.2 then
			ex.setWorldDir(-en.dir, true)
		else
			ex.guard(true)
		end
		ex.wait(hRange(0.04, 0.06))
	end
	ex.stopMove()
end

local function runKerDash(ex: any)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	ex.face(0.22)
	ex.align(true)
	ex.wait(hRange(0.04, 0.07))
	en = ex.enemy()
	me = ex.me()
	if en == nil or me == nil then
		return
	end
	local leadPos = en.position + en.velocity * 0.09
	local dir = dirFlat(me.position, leadPos)
	if dir == Vector3.zero then
		dir = en.dir
	end
	local right = Vector3.new(-dir.Z, 0, dir.X)
	local lateral = en.velocity:Dot(right)
	local sideSign = lateral >= 0 and 1 or -1
	if hChance(0.3) then
		sideSign = -sideSign
	end
	if not ex.beginDash("Forward", dir) then
		return
	end
	local dashAt = ex.now()
	local minDist = en.flatDist
	local passed = false
	while ex.now() - dashAt < 0.44 do
		if ex.dead then
			return
		end
		local e2 = ex.enemy()
		local m2 = ex.me()
		if e2 == nil or m2 == nil then
			return
		end
		local dist = e2.flatDist
		if dist < minDist then
			minDist = dist
		end
		if dist <= 5.2 then
			break
		end
		if minDist < 7.5 and dist > minDist + 1.6 then
			passed = true
		end
		if passed and dist <= 8.5 then
			break
		end
		local elapsed = ex.now() - dashAt
		if elapsed >= 0.11 then
			local behind = flat(e2.position - e2.look * 2.6)
			local toBehind = flat(behind - m2.position)
			if toBehind.Magnitude > 0.05 then
				local side = Vector3.new(-e2.dir.Z, 0, e2.dir.X) * sideSign
				local hook = toBehind.Unit * 0.72 + side * 0.55
				if hook.Magnitude > 0.05 then
					ex.setWorldDir(hook.Unit)
				end
			end
		else
			local d2 = flat(e2.position + e2.velocity * 0.05 - m2.position)
			if d2.Magnitude > 0.05 then
				ex.setWorldDir(d2.Unit)
			end
		end
		ex.wait(0.035)
	end
	ex.stopMove()
	ex.afterDashStrike()
end

local function runHookDash(ex: any)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	ex.face(0.2)
	ex.align(true)
	ex.wait(hRange(0.03, 0.06))
	en = ex.enemy()
	me = ex.me()
	if en == nil or me == nil then
		return
	end
	local toEnemy = en.dir
	local right = Vector3.new(-toEnemy.Z, 0, toEnemy.X)
	local lateral = en.velocity:Dot(right)
	local sideSign = lateral >= 0 and 1 or -1
	if hChance(0.3) then
		sideSign = -sideSign
	end
	if not ex.beginDash("Side", right * sideSign) then
		return
	end
	local dashAt = ex.now()
	local cutAt = dashAt + hRange(0.085, 0.125)
	while ex.now() < dashAt + 0.42 do
		if ex.dead then
			return
		end
		local e2 = ex.enemy()
		local m2 = ex.me()
		if e2 == nil or m2 == nil then
			return
		end
		if e2.flatDist <= 4.6 then
			break
		end
		if ex.now() >= cutAt then
			local behind = flat(e2.position - e2.look * 2.4)
			local aimPoint = e2.flatDist > 7 and (e2.position + e2.velocity * 0.05) or behind
			local d = flat(aimPoint - m2.position)
			if d.Magnitude > 0.05 then
				ex.setWorldDir(d.Unit)
			end
		end
		ex.wait(0.032)
	end
	ex.stopMove()
	ex.afterDashStrike()
end

local function runSideEvade(ex: any)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	local right = Vector3.new(-en.dir.Z, 0, en.dir.X)
	local sideSign = hChance(0.5) and 1 or -1
	local side = right * sideSign
	if not ex.beginDash("Side", side) then
		return
	end
	ex.wait(hRange(0.07, 0.11))
	if ex.dead then
		return
	end
	local en2 = ex.enemy()
	if en2 == nil then
		return
	end
	ex.setWorldDir((-en2.dir * 0.8 + side * 0.35).Unit, true)
	ex.wait(hRange(0.14, 0.22))
	ex.stopMove()
end

local function runM1Chain3(ex: any)
	ex.stopMove()
	ex.face(0.45)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	ex.m1Chain(3)
end

local function runM1Four(ex: any)
	ex.stopMove()
	ex.face(0.5)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	if not ex.m1Chain(3) then
		return
	end
	ex.strike({ retries = 0 })
end

local function runM1ThreeSkill(ex: any, skillName: any)
	ex.stopMove()
	ex.face(0.5)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	if not ex.m1Chain(3) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.4)
	ex.align(true)
	if not ex.skill(skillName, 0.05, 0.09) then
		return
	end
	ex.wait(hRange(0.12, 0.2))
end

local function runM1TwoSkill2(ex: any)
	ex.stopMove()
	ex.face(0.5)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	if not ex.m1Chain(2) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.4)
	ex.align(true)
	if not ex.skill("LethalWhirlwind", 0.04, 0.08) then
		return
	end
	ex.wait(hRange(0.12, 0.2))
end

local function learnedExtra(name: any, minValue: any, maxValue: any, overhead: any, floorValue: any, ceilingValue: any)
	local total = learnedTiming(name, minValue, maxValue)
	if total == nil then
		return nil
	end
	return math.clamp(total - overhead, floorValue, ceilingValue)
end

local function waitSkillAfterUppercut(ex: any, skillName: any)
	if skillName == "FlowingWater" then
		local learned = learnedExtra("upperS1", 0.16, 0.42, 0.15, 0.05, 0.26)
		ex.wait(learned or hRange(0.20, 0.30))
	else
		local learned = learnedExtra("upperS2", 0.32, 0.68, 0.15, 0.14, 0.42)
		ex.wait(learned or hRange(0.40, 0.52))
	end
end

local function runUppercutInto(ex: any, skillName: any)
	ex.stopMove()
	ex.face(0.55)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	if not ex.m1Chain(3) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	if not ex.uppercutStrike() then
		return
	end
	if ex.dead then
		return
	end
	waitSkillAfterUppercut(ex, skillName)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	if not ex.skill(skillName, 0.04, 0.09) then
		return
	end
	ex.wait(hRange(0.18, 0.28))
end

local function runUppercut112(ex: any)
	ex.stopMove()
	ex.face(0.55)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	if not ex.m1Chain(3) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	if not ex.uppercutStrike() then
		return
	end
	if ex.dead then
		return
	end
	local learnedS1 = learnedExtra("upperS1", 0.16, 0.42, 0.15, 0.05, 0.26)
	ex.wait(learnedS1 or hRange(0.20, 0.30))
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	if not ex.skill("FlowingWater", 0.04, 0.08) then
		return
	end
	ex.wait(hRange(0.34, 0.46))
	if ex.dead then
		return
	end
	ex.face(0.5)
	ex.align(true)
	local en = ex.enemy()
	local me = ex.me()
	if en ~= nil and me ~= nil and en.flatDist > 5.0 and ex.dashReady("Side") and ex.dashAllowed("Side") then
		ex.sideDashToward(4.8, 0.3)
		if ex.dead then
			return
		end
		ex.face(0.45)
		ex.align(true)
	end
	if ex.skill("LethalWhirlwind", 0.04, 0.08) then
		ex.wait(hRange(0.12, 0.2))
	end
end

local function runDownslam3(ex: any)
	ex.stopMove()
	ex.face(0.55)
	ex.align(true)
	ex.wait(hRange(0.04, 0.075))
	if not ex.m1Chain(3) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	if not ex.downslamStrike() then
		return
	end
	if ex.dead then
		return
	end
	local learnedS3 = learnedExtra("downslamS3", 0.03, 0.28, 0.12, 0.03, 0.17)
	ex.wait(learnedS3 or hRange(0.07, 0.13))
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	if not ex.skill("HuntersGrasp", 0.03, 0.07) then
		return
	end
	local hpBefore = ex.targetHealth()
	local graspDeadline = ex.now() + 0.42
	local graspHit = false
	while ex.now() < graspDeadline do
		if ex.dead then
			return
		end
		local hpNow = ex.targetHealth()
		if hpNow ~= nil and hpBefore ~= nil and hpNow <= hpBefore - 0.001 then
			graspHit = true
			break
		end
		ex.wait(0.02)
		if graspHit then
			break
		end
	end
	if ex.dead then
		return
	end
	ex.wait(hRange(0.03, 0.06))
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	local en = ex.enemy()
	if en ~= nil and en.flatDist <= STRIKE_RANGE + 0.35 then
		ex.strike({ range = STRIKE_RANGE + 0.35, retries = 0 })
	end
	if ex.dead then
		return
	end
	en = ex.enemy()
	local me = ex.me()
	if en ~= nil and me ~= nil and en.flatDist > 4.8 and ex.dashReady("Side") and ex.dashAllowed("Side") then
		ex.sideDashToward(4.8, 0.34)
		if ex.dead then
			return
		end
	end
	for _ = 1, 2 do
		if ex.dead or not ex.canAct() then
			return
		end
		ex.face(0.45)
		ex.align(true)
		local e2 = ex.enemy()
		if e2 == nil or e2.flatDist > STRIKE_RANGE + 0.4 then
			break
		end
		if not ex.strike({ range = STRIKE_RANGE + 0.4, retries = 0 }) then
			break
		end
	end
end

local function runCounterPrey(ex: any)
	local en = ex.enemy()
	if en == nil then
		return
	end
	local hp0 = en.hpRatio
	ex.stopMove()
	ex.face(0.3)
	ex.align(true)
	if not ex.skill("PreysPeril", 0.02, 0.05) then
		return
	end
	local untilAt = ex.now() + hRange(0.72, 0.95)
	local triggered = false
	while ex.now() < untilAt do
		if ex.dead then
			return
		end
		local e2 = ex.enemy()
		if e2 ~= nil and (e2.stunned or e2.hpRatio < hp0 - 0.015) then
			triggered = true
			break
		end
		ex.wait(0.03)
	end
	if not triggered then
		return
	end
	ex.wait(hRange(0.24, 0.36))
	if ex.dead then
		return
	end
	ex.face(0.5)
	ex.align(true)
	local e2 = ex.enemy()
	local m2 = ex.me()
	if e2 ~= nil and m2 ~= nil and e2.flatDist > 6.0 and ex.dashReady("Side") and ex.dashAllowed("Side") then
		ex.sideDashToward(4.8, 0.3)
		if ex.dead then
			return
		end
	end
	ex.afterDashStrike()
end

local PLAN_DEFS: { any } = {
	{
		id = "guard_approach",
		name = "Guard Approach",
		role = "approach",
		minRange = 4.8,
		maxRange = 999,
		maxTime = 2.0,
		cost = 1,
		guard = true,
		run = runApproach(true, 4.6, 1.35),
	},
	{
		id = "approach",
		name = "Approach",
		role = "approach",
		minRange = 4.6,
		maxRange = 999,
		maxTime = 1.8,
		cost = 1,
		run = runApproach(false, 4.4, 1.15),
	},
	{
		id = "strafe_guard",
		name = "Strafe Guard",
		role = "spacing",
		minRange = 4.5,
		maxRange = 13.5,
		maxTime = 1.0,
		cost = 1,
		run = runStrafeGuard,
	},
	{
		id = "retreat_guard",
		name = "Retreat Reset",
		role = "retreat",
		maxRange = 11.5,
		maxTime = 1.0,
		cost = 1,
		run = runRetreatGuard,
	},
	{
		id = "bait_guard",
		name = "Wait / Bait",
		role = "bait",
		minRange = 5.0,
		maxRange = 16,
		maxTime = 1.1,
		cost = 1,
		run = runBaitGuard,
	},
	{
		id = "ker_dash",
		name = "Ker Dash",
		role = "dash",
		minRange = 6.2,
		maxRange = 16.5,
		maxTime = 2.0,
		cost = 2,
		dashSlots = { "Forward" },
		run = runKerDash,
	},
	{
		id = "hook_dash",
		name = "Hook Dash",
		role = "dash",
		minRange = 4.0,
		maxRange = 11.5,
		maxTime = 1.7,
		cost = 2,
		dashSlots = { "Side" },
		run = runHookDash,
	},
	{
		id = "side_evade",
		name = "Side Dash Evade",
		role = "evade",
		maxRange = 10.5,
		maxTime = 0.9,
		cost = 1,
		requirePressure = true,
		dashSlots = { "Side" },
		run = runSideEvade,
	},
	{
		id = "m1_chain_3",
		name = "M1 x3",
		role = "m1",
		maxRange = 5.6,
		maxTime = 1.8,
		cost = 2,
		run = runM1Chain3,
	},
	{
		id = "m1_four",
		name = "M1 x4 Knockback",
		role = "m1",
		maxRange = 5.6,
		maxTime = 2.1,
		cost = 2,
		run = runM1Four,
	},
	{
		id = "m1_3_1",
		name = "M1 x3 > Skill 1",
		role = "skill",
		maxRange = 5.6,
		maxTime = 2.5,
		cost = 3,
		skills = { "FlowingWater" },
		run = function(ex: any)
			runM1ThreeSkill(ex, "FlowingWater")
		end,
	},
	{
		id = "m1_2_2",
		name = "M1 x2 > Skill 2",
		role = "skill",
		maxRange = 5.6,
		maxTime = 2.2,
		cost = 3,
		skills = { "LethalWhirlwind" },
		run = runM1TwoSkill2,
	},
	{
		id = "m1_3_grasp",
		name = "M1 x3 > Skill 3",
		role = "skill",
		maxRange = 5.6,
		maxTime = 2.5,
		cost = 3,
		skills = { "HuntersGrasp" },
		run = function(ex: any)
			runM1ThreeSkill(ex, "HuntersGrasp")
		end,
	},
	{
		id = "uppercut_1",
		name = "Uppercut > Skill 1",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.0,
		cost = 3,
		skills = { "FlowingWater" },
		run = function(ex: any)
			runUppercutInto(ex, "FlowingWater")
		end,
	},
	{
		id = "uppercut_2",
		name = "Uppercut > Skill 2",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.2,
		cost = 3,
		skills = { "LethalWhirlwind" },
		run = function(ex: any)
			runUppercutInto(ex, "LethalWhirlwind")
		end,
	},
	{
		id = "upper_1_2",
		name = "Uppercut > 1 > 2",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.8,
		cost = 4,
		skills = { "FlowingWater", "LethalWhirlwind" },
		run = runUppercut112,
	},
	{
		id = "downslam_3",
		name = "Downslam > 3 > Catch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.8,
		cost = 4,
		skills = { "HuntersGrasp" },
		run = runDownslam3,
	},
	{
		id = "counter_prey",
		name = "Prey's Peril Counter",
		role = "counter",
		maxRange = 8.5,
		maxTime = 3.0,
		cost = 3,
		skills = { "PreysPeril" },
		requirePressure = true,
		run = runCounterPrey,
	},
}
PLANS = PLAN_DEFS

for index, plan in ipairs(PLANS) do
	plan.index = index
	plan.skills = plan.skills or {}
	plan.dashSlots = plan.dashSlots or {}
	plan.minRange = plan.minRange or 0
	plan.maxRange = plan.maxRange or 8
	plan.maxTime = plan.maxTime or 3.4
	plan.needsSkills = #plan.skills > 0
	plan.needsCombos = plan.role == "combo"
	local defaultCost = 1 + #plan.skills + #plan.dashSlots
	plan.cost = math.clamp(tonumber(plan.cost) or defaultCost, 1, 5)
	PLAN_BY_ID[plan.id] = plan
end

-- ---------------------------------------------------------------------------
-- Executor helpers exposed to plans
-- ---------------------------------------------------------------------------
local function newExecutor(token: any, entry: any): any
	local ex: any = {
		token = token,
		entry = entry,
		dead = false,
		deadline = nil,
	}
	if entry ~= nil and entry.at ~= nil then
		ex.deadline = entry.at + (tonumber(entry.maxTime) or 3.4)
	end

	function ex.check()
		if ex.token ~= state.gen then
			ex.dead = true
		elseif ex.deadline ~= nil and nowFn() > ex.deadline + 0.35 then
			ex.dead = true
		end
		return not ex.dead
	end

	function ex.now()
		return nowFn()
	end

	function ex.wait(sec: any)
		if ex.dead then
			return
		end
		local wake = nowFn() + math.max(0.005, tonumber(sec) or 0.02)
		coroutine.yield(wake)
		ex.check()
	end

	function ex.waitRange(a: any, b: any)
		ex.wait(hRange(a, b))
	end

	function ex.targetHealth()
		local ch = rt.lockCharacter
		if ch == nil or ch.Parent == nil then
			return nil
		end
		local hum = findHumanoid(ch)
		if hum == nil then
			return nil
		end
		return math.max(0, tonumber(hum.Health) or 0)
	end

	function ex.canAct()
		if ex.dead or not ex.check() then
			return false
		end
		local me = sampleMe()
		if me == nil or me.stunned then
			return false
		end
		return true
	end

	function ex.align(snap: any)
		local en = sampleEnemy()
		local myChar = LocalPlayer.Character
		if en == nil or myChar == nil then
			return
		end
		local lead = en.position + (en.velocity or Vector3.zero) * 0.04
		rotateToward(myChar, lead, snap and 6.0 or 4.2)
	end

	function ex.face(duration: any)
		rt.faceUntil = math.max(rt.faceUntil, nowFn() + (duration or 0.2))
	end

	function ex.pollDamage(hp0: any, timeout: any, poll: any)
		if hp0 == nil then
			return false
		end
		local deadline = nowFn() + math.max(0.05, tonumber(timeout) or 0.35)
		local step = math.clamp(tonumber(poll) or 0.018, 0.01, 0.05)
		while nowFn() < deadline do
			if ex.dead or not ex.check() then
				return false
			end
			local hp = ex.targetHealth()
			if hp == nil then
				return true
			end
			if hp <= hp0 - 0.001 then
				return true
			end
			ex.wait(step)
		end
		local hp = ex.targetHealth()
		if hp == nil then
			return true
		end
		return hp <= hp0 - 0.001
	end

	function ex.clickUntilDamage(hp0: any, timeout: any)
		local startHp = hp0
		if startHp == nil then
			startHp = ex.targetHealth()
		end
		if startHp == nil then
			return false
		end
		Input.click(hHold(0.06, 0.10))
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		return ex.pollDamage(startHp, timeout or 0.36, 0.018)
	end

	function ex.strike(opts: any)
		opts = opts or {}
		local attempts = tonumber(opts.retries)
		if attempts == nil then
			attempts = 1
		end
		local maxRange = tonumber(opts.range) or STRIKE_RANGE
		for attempt = 0, attempts do
			if ex.dead or not ex.canAct() then
				return false
			end
			local en = sampleEnemy()
			if en == nil or en.flatDist > maxRange then
				return false
			end
			ex.stopMove()
			ex.face(0.34)
			ex.align(true)
			if opts.beforeWait ~= nil then
				ex.wait(opts.beforeWait)
				if ex.dead or not ex.canAct() then
					return false
				end
				ex.align(true)
			end
			en = sampleEnemy()
			if en == nil or en.flatDist > maxRange then
				return false
			end
			local hp0 = ex.targetHealth()
			if hp0 == nil then
				return false
			end
			local hold = hHold(opts.holdMin or 0.055, opts.holdMax or 0.10)
			local gap
			local learnedGap = learnedTiming("m1Gap", 0.17, 0.38)
			if learnedGap ~= nil then
				gap = learnedGap
			else
				gap = hRange(0.20, 0.28)
			end
			local clickAt = nowFn()
			Input.click(hold)
			if ex.entry ~= nil then
				ex.entry.attempted = true
			end
			local timeout = opts.hitTimeout or math.min(0.42, math.max(0.24, gap + 0.14))
			local hit = ex.pollDamage(hp0, timeout, 0.018)
			if hit then
				local elapsed = nowFn() - clickAt
				local settle = math.clamp(gap - elapsed, 0.02, 0.28)
				ex.wait(settle + hRange(0, 0.016))
				return not ex.dead
			end
			if attempt < attempts then
				ex.wait(hRange(0.035, 0.065))
			end
		end
		return false
	end

	function ex.m1Chain(count: any, opts: any)
		count = math.floor(tonumber(count) or 1)
		for _ = 1, count do
			if not ex.strike(opts) then
				return false
			end
		end
		return true
	end

	function ex.uppercutStrike()
		if ex.dead or not ex.canAct() then
			return false
		end
		local en = sampleEnemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.5 then
			return false
		end
		ex.stopMove()
		ex.face(0.55)
		ex.align(true)
		ex.wait(hRange(0.03, 0.06))
		if ex.dead or not ex.canAct() then
			return false
		end
		en = sampleEnemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.5 then
			return false
		end
		local hp0 = ex.targetHealth()
		if hp0 == nil then
			return false
		end
		Input.keyDown(SPACE, 1.4)
		ex.wait(hRange(0.035, 0.07))
		if ex.dead then
			Input.keyUp(SPACE)
			return false
		end
		ex.align(true)
		local hold = hHold(0.06, 0.10)
		Input.click(hold)
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		local hit = ex.pollDamage(hp0, 0.46, 0.018)
		ex.wait(hit and hRange(0.055, 0.09) or hRange(0.05, 0.08))
		Input.keyUp(SPACE)
		return hit and not ex.dead
	end

	function ex.downslamStrike()
		if ex.dead or not ex.canAct() then
			return false
		end
		local en = sampleEnemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.6 then
			return false
		end
		ex.stopMove()
		ex.face(0.6)
		ex.align(true)
		ex.wait(hRange(0.025, 0.055))
		if ex.dead or not ex.canAct() then
			return false
		end
		Input.keyDown(SPACE, 0.4)
		ex.wait(hHold(0.045, 0.075))
		Input.keyUp(SPACE)
		local jumpAt = nowFn()
		local learnedJump = learnedTiming("jumpToM1", 0.025, 0.13)
		local jumpWait = learnedJump or hRange(0.04, 0.085)
		local targetAt = jumpAt + jumpWait
		while nowFn() < targetAt do
			if ex.dead then
				return false
			end
			ex.wait(math.min(0.018, targetAt - nowFn()))
		end
		local airDeadline = nowFn() + 0.09
		while nowFn() < airDeadline do
			if ex.dead then
				return false
			end
			local me = sampleMe()
			if me == nil then
				return false
			end
			if me.airborne then
				break
			end
			ex.wait(0.018)
		end
		lockAutoRotate()
		Input.keyDown(S, 0.8)
		ex.face(0.6)
		ex.align(true)
		ex.wait(hRange(0.022, 0.045))
		if ex.dead or not ex.canAct() then
			Input.keyUp(S)
			restoreAutoRotate()
			return false
		end
		ex.face(0.5)
		ex.align(true)
		en = sampleEnemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.8 then
			Input.keyUp(S)
			restoreAutoRotate()
			return false
		end
		local hp0 = ex.targetHealth()
		if hp0 == nil then
			Input.keyUp(S)
			restoreAutoRotate()
			return false
		end
		local hold = hHold(0.06, 0.10)
		Input.click(hold)
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		local hit = ex.pollDamage(hp0, 0.42, 0.018)
		ex.wait(hRange(0.045, 0.075))
		Input.keyUp(S)
		restoreAutoRotate()
		return hit and not ex.dead
	end

	function ex.slotReady(name: any)
		return nowFn() >= (rt.skillReadyAt[name] or 0)
	end

	function ex.dashReady(slot: any)
		return nowFn() >= (rt.dashReadyAt[slot] or 0)
	end

	function ex.dashAllowed(slot: any)
		local f = CONFIG.Fights
		if f == nil then
			return false
		end
		if f.UseDashes == false then
			return false
		end
		if slot == "Side" and f.UseSideDashes == false then
			return false
		end
		return true
	end

	function ex.skill(name: any, afterMin: any, afterMax: any)
		if ex.dead or not ex.check() then
			return false
		end
		local code = SKILL_KEYS[name]
		if code == nil then
			return false
		end
		if not ex.slotReady(name) then
			return false
		end
		if not ex.canAct() then
			return false
		end
		local hold = hHold(0.055, 0.095)
		Input.keyDown(code, hold + 0.3)
		ex.wait(hold)
		Input.keyUp(code)
		markSkillUsed(name)
		ex.wait(hRange(afterMin or 0.03, afterMax or 0.07))
		return true
	end

	function ex.setKeys(keyList: any)
		if ex.dead then
			return
		end
		table.clear(desired)
		for _, code in ipairs(keyList) do
			desired[code] = true
		end
		applyIntent()
	end

	function ex.setWorldDir(worldDir: any, guard: any)
		if ex.dead then
			return
		end
		local camLook, camRight = camBasis()
		local keys = keysToward(worldDir, camLook, camRight)
		table.clear(desired)
		for _, code in ipairs(keys) do
			desired[code] = true
		end
		if guard ~= nil then
			guardDesired = guard == true
		end
		applyIntent()
	end

	function ex.guard(on: any)
		if ex.dead then
			return
		end
		guardDesired = on == true
		applyIntent()
	end

	function ex.stopMove()
		table.clear(desired)
		guardDesired = false
		applyIntent()
	end

	function ex.beginDash(slot: any, worldDir: any)
		if ex.dead or not ex.check() then
			return false
		end
		if not ex.dashReady(slot) or not ex.dashAllowed(slot) then
			return false
		end
		if not ex.canAct() then
			return false
		end
		local camLook, camRight = camBasis()
		local keys = keysToward(worldDir, camLook, camRight)
		table.clear(desired)
		for _, code in ipairs(keys) do
			desired[code] = true
		end
		guardDesired = false
		applyIntent()
		ex.wait(hRange(0.03, 0.055))
		if ex.dead or not ex.check() then
			return false
		end
		local hold = hHold(0.065, 0.105)
		Input.keyDown(Q, hold + 0.3)
		ex.wait(hold)
		Input.keyUp(Q)
		markDashUsed(slot)
		ex.wait(hRange(0.015, 0.035))
		return true
	end

	function ex.closeTo(targetDist: any, timeout: any, guardUp: any)
		local deadline = nowFn() + (tonumber(timeout) or 0.5)
		while nowFn() < deadline do
			if ex.dead or not ex.canAct() then
				break
			end
			local en = sampleEnemy()
			if en == nil or en.flatDist <= (targetDist or STRIKE_CLOSE) then
				break
			end
			ex.setWorldDir(en.dir, guardUp == true)
			ex.wait(hRange(0.035, 0.06))
		end
		ex.stopMove()
	end

	function ex.sideDashToward(stopDist: any, timeout: any)
		if ex.dead or not ex.canAct() then
			return false
		end
		local en = sampleEnemy()
		local me = sampleMe()
		if en == nil or me == nil then
			return false
		end
		local dir = dirFlat(me.position, en.position + en.velocity * 0.1)
		if dir == Vector3.zero then
			dir = en.dir
		end
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local sideSign = hChance(0.5) and 1 or -1
		local dashDir = dir * 0.72 + right * sideSign * 0.42
		if dashDir.Magnitude > 0.05 then
			dashDir = dashDir.Unit
		else
			dashDir = dir
		end
		if not ex.beginDash("Side", dashDir) then
			return false
		end
		local untilAt = nowFn() + (tonumber(timeout) or 0.32)
		local arrived = false
		while nowFn() < untilAt do
			if ex.dead then
				ex.stopMove()
				return false
			end
			local e2 = sampleEnemy()
			local m2 = sampleMe()
			if e2 == nil or m2 == nil then
				break
			end
			if e2.flatDist <= (stopDist or 4.8) then
				arrived = true
				break
			end
			local d2 = flat(e2.position + e2.velocity * 0.06 - m2.position)
			if d2.Magnitude > 0.05 then
				ex.setWorldDir(d2.Unit)
			end
			ex.wait(0.03)
		end
		ex.stopMove()
		return arrived
	end

	function ex.nudgeToward(duration: any, guardUp: any)
		local untilAt = nowFn() + (tonumber(duration) or 0.12)
		while nowFn() < untilAt do
			if ex.dead or not ex.canAct() then
				break
			end
			local en = sampleEnemy()
			if en == nil then
				break
			end
			ex.setWorldDir(en.dir, guardUp == true)
			ex.wait(hRange(0.03, 0.05))
		end
		ex.stopMove()
	end

	function ex.me()
		return sampleMe()
	end

	function ex.enemy()
		return sampleEnemy()
	end

	function ex.afterDashStrike()
		if ex.dead or not ex.canAct() then
			return
		end
		local en = ex.enemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.4 then
			return
		end
		ex.stopMove()
		ex.face(0.42)
		ex.align(true)
		if not ex.strike({ range = STRIKE_RANGE + 0.4, retries = 0 }) then
			return
		end
		if ex.dead or not ex.canAct() then
			return
		end
		en = ex.enemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.3 then
			return
		end
		if en.blocked and ex.slotReady("FlowingWater") then
			ex.face(0.4)
			ex.align(true)
			ex.skill("FlowingWater", 0.04, 0.08)
			return
		end
		ex.face(0.42)
		ex.align(true)
		ex.strike({ range = STRIKE_RANGE + 0.3, retries = 0 })
	end

	return ex
end

-- ---------------------------------------------------------------------------
-- Reward attribution and learning
-- ---------------------------------------------------------------------------
local function entryActive(e: any, now: any)
	if e == nil then
		return false
	end
	if e.endedAt == nil then
		return true
	end
	return now - e.endedAt <= TAIL_WINDOW
end

local function creditDealt(dmg: any, now: any)
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if entryActive(e, now) and e.attempted then
			e.dealt += dmg
			return e
		end
	end
	return nil
end

local function creditTaken(dmg: any, now: any)
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if entryActive(e, now) then
			e.taken += dmg
			return e
		end
	end
	return nil
end

local function creditKill(now: any)
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if entryActive(e, now) and e.attempted then
			e.kills += 1
			return e
		end
	end
	local active = rt.activeEntry
	if active ~= nil then
		active.kills += 1
		return active
	end
	return nil
end

local function creditDeath(now: any)
	local active = rt.activeEntry
	if active ~= nil then
		active.deaths += 1
		return active
	end
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if entryActive(e, now) then
			e.deaths += 1
			return e
		end
	end
	return nil
end

local function countContexts()
	local total = 0
	for _, cxt in pairs(bandit.contexts) do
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

local function ctxTotal(cxt: any)
	local total = 0
	if type(cxt) == "table" then
		for _, entry in pairs(cxt) do
			if type(entry) == "table" then
				total += tonumber(entry.n) or 0
			end
		end
	end
	return total
end

local function banditUpdate(ctxKey: any, planId: any, reward: any)
	if type(ctxKey) ~= "string" or ctxKey == "" or PLAN_BY_ID[planId] == nil then
		return
	end
	local cxt = bandit.contexts[ctxKey]
	if type(cxt) ~= "table" then
		if countContexts() >= MAX_CONTEXTS then
			return
		end
		cxt = {}
		bandit.contexts[ctxKey] = cxt
	end
	local entry = cxt[planId]
	local lr = math.clamp(tonumber(CONFIG.Brain.LearningRate) or 0.35, 0.001, 1)
	if type(entry) ~= "table" then
		cxt[planId] = { n = 1, mean = reward }
	else
		entry.n += 1
		local alpha = math.max(lr, 1 / entry.n)
		entry.mean += alpha * (reward - entry.mean)
	end
	dirty = true
	updatesSinceSave += 1
	stats.updatedAt = os.time()
end

local function settleEntry(e: any, now: any)
	if not state.training then
		return
	end
	local dealt = e.dealt or 0
	local taken = e.taken or 0
	local kills = e.kills or 0
	local deaths = e.deaths or 0
	local aggressive = ATTACK_ROLES[e.role] == true
	local active = dealt > 0 or taken > 0 or kills > 0 or deaths > 0 or (aggressive and e.attempted)
	if not active then
		return
	end
	local reward = dealt / 25 - 0.7 * taken / 25 + 4 * kills - 3 * deaths
	if aggressive and e.attempted and dealt <= 0 then
		reward -= 0.2
	elseif dealt > 0 then
		reward += 0.06
	end
	stats.totalReward += reward
	stats.rewardCount += 1
	stats.avgReward = stats.totalReward / stats.rewardCount
	stats.lastReward = reward
	stats.updatedAt = os.time()
	banditUpdate(e.ctxKey, e.planId, reward)
end

local function flushTrail(now: any)
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if e.endedAt ~= nil and now - e.endedAt > TAIL_WINDOW then
			settleEntry(e, now)
			table.remove(rt.trail, i)
		end
	end
	if #rt.trail > MAX_TRAIL then
		local e = rt.trail[1]
		if e ~= nil and e ~= rt.activeEntry then
			settleEntry(e, now)
			table.remove(rt.trail, 1)
		end
	end
end

local function finishEntry(now: any)
	local e = rt.activeEntry
	if e ~= nil and e.endedAt == nil then
		e.endedAt = now
	end
	rt.activeEntry = nil
end

local function noteCombat(now: any)
	if not rt.inFight then
		rt.inFight = true
		rt.winRecorded = false
		rt.lossRecorded = false
		stats.fights += 1
		dirty = true
	end
	rt.lastCombatAt = now
end

local function registerKill(now: any)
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

-- ---------------------------------------------------------------------------
-- Context, bias, selection
-- ---------------------------------------------------------------------------
local function buildContext(me: any, target: any, enemies: any)
	local agg = math.clamp(tonumber(CONFIG.Fights.Aggression) or 0.55, 0, 1)
	local style = tostring(CONFIG.Fights.Style or "Normal")
	local now = nowFn()
	local hp = 1
	local myPos = nil
	local myVel = Vector3.zero
	local selfStunned = false
	if me ~= nil then
		hp = hpRatioOf(me)
		myPos = me.position
		myVel = me.velocity or Vector3.zero
		selfStunned = me.stunned == true
	end
	local d = 999
	local stunned = false
	local blocking = false
	local dashing = false
	local enemyHp = 1
	local nearby = 0
	local behind = false
	local enemyAbove = 0
	local enemyAirborne = false
	local closing = 0
	local pressure = false
	if target ~= nil then
		d = targetDistance(target)
		stunned = target.stunned == true
		blocking = target.blocking == true
		dashing = target.dashing == true
		enemyHp = hpRatioOf(target)
		local enemyVel = target.velocity or Vector3.zero
		if myPos ~= nil and target.position ~= nil then
			enemyAbove = target.position.Y - myPos.Y
			enemyAirborne = target.airborne == true or (enemyAbove > 2.2 and math.abs(tonumber(target.vertical) or 0) > 0.5)
			local delta = flat(target.position - myPos)
			if delta.Magnitude > 0.05 then
				local dir = delta.Unit
				closing = -(enemyVel - myVel):Dot(dir)
				local look = target.look
				if look ~= nil and look.Magnitude > 0.05 then
					behind = look:Dot(-dir) <= -0.35
				end
			end
		end
		if d <= 11 and (dashing or closing >= 15 or (now - (rt.lastSelfDamageAt or -99)) <= 0.65) then
			pressure = true
		end
		if type(enemies) == "table" then
			for _, e in ipairs(enemies) do
				if e ~= nil and e.character ~= target.character and targetDistance(e) <= 16 then
					nearby += 1
				end
			end
		end
	end
	local bucket = distBucket(d)
	local hb = hpBucket(hp)
	local ctx = {
		distance = d,
		bucket = bucket,
		stunned = stunned,
		blocking = blocking,
		dashing = dashing,
		closing = closing,
		pressure = pressure,
		hpRatio = hp,
		hpBucket = hb,
		enemyHpRatio = enemyHp,
		enemyLow = enemyHp < 0.35,
		lowHp = hp < 0.35,
		crowd = nearby >= 1,
		nearby = nearby,
		behind = behind,
		enemyAbove = enemyAbove,
		enemyAirborne = enemyAirborne,
		selfStunned = selfStunned,
		agg = agg,
		style = style,
	}
	ctx.key = bucket
		.. (stunned and "S" or "-")
		.. (blocking and "B" or "-")
		.. (ctx.enemyLow and "L" or "-")
	return ctx
end

local function planEligible(plan: any, ctx: any, now: any)
	local f = CONFIG.Fights
	if f == nil then
		return false
	end
	if ctx.selfStunned then
		return false
	end
	if plan.heroOnly and currentMoveset() ~= "HeroHunter" then
		return false
	end
	if plan.guard and f.GuardApproach == false then
		return false
	end
	if plan.needsSkills and f.UseSkills == false then
		return false
	end
	if plan.needsSkills and currentMoveset() ~= "HeroHunter" then
		return false
	end
	if plan.needsCombos and f.UseCombos == false then
		return false
	end
	if plan.skills ~= nil then
		for _, name in ipairs(plan.skills) do
			if now < (rt.skillReadyAt[name] or 0) then
				return false
			end
		end
	end
	if plan.dashSlots ~= nil then
		for _, slot in ipairs(plan.dashSlots) do
			if slot == "Side" then
				if f.UseDashes == false or f.UseSideDashes == false then
					return false
				end
			elseif f.UseDashes == false then
				return false
			end
			if now < (rt.dashReadyAt[slot] or 0) then
				return false
			end
		end
	end
	if plan.requirePressure and not ctx.pressure then
		return false
	end
	if ctx.distance < plan.minRange or ctx.distance > plan.maxRange then
		return false
	end
	return true
end

local function planBias(plan: any, c: any)
	local agg = math.clamp(tonumber(c.agg) or 0.55, 0, 1)
	local def = 1 - agg
	if c.style == "Aggressive" then
		agg = math.min(1, agg + 0.2)
		def = 1 - agg
	elseif c.style == "Defensive" then
		agg = math.max(0, agg - 0.15)
		def = 1 - agg
	elseif c.style == "Adaptive" then
		if c.enemyLow or c.stunned then
			agg = math.min(1, agg + 0.2)
		end
		if c.lowHp or c.crowd or c.enemyHpRatio > c.hpRatio + 0.25 then
			def = math.min(1, def + 0.25)
		end
	end
	local id = plan.id
	local d = tonumber(c.distance) or 999
	local blocking = c.blocking == true
	local stunned = c.stunned == true
	local enemyLow = c.enemyLow == true
	local lowHp = c.lowHp == true
	local pressure = c.pressure == true
	local airborne = c.enemyAirborne == true or (tonumber(c.enemyAbove) or 0) > 2.5
	local b = 0
	if id == "guard_approach" or id == "approach" then
		local guard = id == "guard_approach"
		if d <= 5.6 then
			b = 0.10 + 0.08 * agg
			if blocking then
				b += 0.08
			end
		elseif d <= 9.5 then
			b = 0.95 + 0.18 * agg
		elseif d <= 18 then
			b = 1.05 + 0.18 * agg
		else
			b = 1.25 + 0.18 * agg
		end
		if guard then
			b += 0.05 * def
			if pressure then
				b += 0.08
			end
		elseif blocking then
			b -= 0.12
		end
		if pressure and not guard then
			b -= 0.08
		end
	elseif id == "strafe_guard" then
		b = 0.10 + 0.20 * def
		if blocking then
			b += 0.12
		end
		if stunned then
			b -= 0.35
		end
		if pressure then
			b += 0.08
		end
	elseif id == "retreat_guard" then
		b = 0.12 + 0.38 * def
		if lowHp then
			b += 0.40
		end
		if c.crowd then
			b += 0.25
		end
		if enemyLow and not lowHp then
			b -= 0.30
		end
		if stunned then
			b -= 0.40
		end
	elseif id == "bait_guard" then
		b = 0.08 + 0.14 * def
		if blocking then
			b += 0.22
		end
		if pressure then
			b += 0.10
		end
		if stunned then
			b -= 0.50
		end
		if enemyLow then
			b -= 0.20
		end
	elseif id == "ker_dash" then
		b = 0.40 + 0.22 * agg
		if blocking then
			b += 0.18
		end
		if stunned then
			b -= 0.20
		end
		if d <= 5.6 then
			b -= 0.20
		end
	elseif id == "hook_dash" then
		b = 0.38 + 0.22 * agg
		if blocking then
			b += 0.22
		end
		if pressure then
			b += 0.12
		end
		if stunned then
			b -= 0.40
		end
		if enemyLow then
			b += 0.08
		end
	elseif id == "side_evade" then
		b = 0.32 + 0.22 * def
		if pressure then
			b += 0.25
		end
		if c.dashing then
			b += 0.35
		end
		if lowHp then
			b += 0.20
		end
		if c.crowd then
			b += 0.10
		end
		if stunned then
			b -= 0.50
		end
	elseif id == "m1_chain_3" then
		b = 0.46 + 0.15 * agg
		if blocking then
			b -= 0.35
		end
		if enemyLow then
			b += 0.08
		end
		if stunned then
			b += 0.05
		end
	elseif id == "m1_four" then
		b = 0.50 + 0.15 * agg
		if enemyLow then
			b += 0.15
		end
		if blocking then
			b -= 0.35
		end
		if stunned then
			b += 0.05
		end
	elseif id == "m1_3_1" then
		b = 0.73 + 0.18 * agg
		if blocking then
			b += 0.05
		end
		if stunned then
			b += 0.05
		end
		if enemyLow then
			b += 0.05
		end
	elseif id == "m1_2_2" then
		b = 0.69 + 0.18 * agg
		if stunned then
			b += 0.10
		end
		if blocking then
			b -= 0.35
		end
		if enemyLow then
			b += 0.05
		end
	elseif id == "m1_3_grasp" then
		b = 0.81 + 0.18 * agg
		if stunned then
			b += 0.12
		end
		if blocking then
			b += 0.12
		end
		if enemyLow then
			b += 0.08
		end
		if airborne then
			b -= 1.2
		end
	elseif id == "uppercut_1" then
		b = 0.90 + 0.18 * agg
		if stunned then
			b += 0.05
		end
		if blocking then
			b -= 0.6
		end
		if enemyLow then
			b += 0.08
		end
		if airborne then
			b -= 0.9
		end
	elseif id == "uppercut_2" then
		b = 0.86 + 0.18 * agg
		if stunned then
			b += 0.05
		end
		if blocking then
			b -= 0.6
		end
		if enemyLow then
			b += 0.08
		end
		if airborne then
			b -= 0.9
		end
	elseif id == "upper_1_2" then
		b = 0.94 + 0.18 * agg
		if stunned then
			b += 0.08
		end
		if blocking then
			b -= 0.65
		end
		if enemyLow then
			b += 0.10
		end
		if airborne then
			b -= 0.9
		end
	elseif id == "downslam_3" then
		b = 0.98 + 0.20 * agg
		if blocking then
			b += 0.25
		end
		if stunned then
			b += 0.12
		end
		if enemyLow then
			b += 0.08
		end
		if airborne then
			b -= 0.95
		end
	elseif id == "counter_prey" then
		b = 0.57
		if c.dashing then
			b += 0.35
		end
		if pressure then
			b += 0.25
		end
		if (tonumber(c.closing) or 0) > 20 then
			b += 0.10
		end
		if lowHp then
			b += 0.08
		end
		if stunned then
			b -= 0.80
		end
	end
	return b
end

local function ucbScore(entry: any, totalN: any, c: any)
	local n = 0
	local mean = 0
	if type(entry) == "table" then
		n = tonumber(entry.n) or 0
		mean = tonumber(entry.mean) or 0
	end
	local logTerm = math.log(totalN + 1)
	if n <= 0 then
		return mean + c * math.sqrt(logTerm) + UNTRUSTED_BONUS
	end
	return mean + c * math.sqrt(logTerm / n)
end

local function learnedBonus(plan: any)
	if CONFIG.Brain == nil or CONFIG.Brain.LearnFromMe ~= true then
		return 0
	end
	if Recorder == nil or type(Recorder.planBonus) ~= "function" then
		return 0
	end
	local ok, bonus = pcall(Recorder.planBonus, plan.id)
	if not ok or type(bonus) ~= "number" or bonus ~= bonus then
		return 0
	end
	local weight = math.clamp(tonumber(CONFIG.Brain.PatternWeight) or 0.45, 0, 2)
	return weight * math.clamp(bonus, 0, 1)
end

local function eligibleTotalN(cxt: any, eligible: any)
	local total = 0
	if type(cxt) ~= "table" then
		return 0
	end
	for _, plan in ipairs(eligible) do
		local entry = cxt[plan.id]
		if type(entry) == "table" then
			total += tonumber(entry.n) or 0
		end
	end
	return total
end

local function selectPlan(ctx: any, now: any)
	local eligible = {}
	local biases = {}
	local pool = {}
	for _, plan in ipairs(PLANS) do
		if planEligible(plan, ctx, now) then
			eligible[#eligible + 1] = plan
			local bias = planBias(plan, ctx)
			biases[plan.id] = bias
			if bias >= 0.1 then
				pool[#pool + 1] = plan
			end
		end
	end
	local count = #eligible
	if count == 0 then
		return nil
	end
	local exploration = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.06, 0, 1)
	if exploration > 0 and hChance(exploration) then
		local choices = pool
		if #choices == 0 then
			choices = eligible
		end
		local idx = math.floor(hRng() * #choices) + 1
		if idx < 1 then
			idx = 1
		elseif idx > #choices then
			idx = #choices
		end
		return choices[idx]
	end
	local cxt = bandit.contexts[ctx.key]
	local totalN = eligibleTotalN(cxt, eligible)
	local c = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.06, 0, 3)
	local bestPlan = nil
	local bestScore = -math.huge
	for _, plan in ipairs(eligible) do
		local entry = nil
		if type(cxt) == "table" then
			entry = cxt[plan.id]
		end
		local score = ucbScore(entry, totalN, c) + (biases[plan.id] or 0) + learnedBonus(plan) + hRange(-0.01, 0.01)
		if score > bestScore then
			bestScore = score
			bestPlan = plan
		end
	end
	return bestPlan
end

-- ---------------------------------------------------------------------------
-- Target resolution
-- ---------------------------------------------------------------------------
local function safeMe()
	local ok, me = pcall(World.me)
	if ok and type(me) == "table" then
		return me
	end
	return nil
end

local function safeEnemies()
	local ok, list = pcall(World.enemies)
	if ok and type(list) == "table" then
		return list
	end
	return {}
end

local function targetMode()
	if CONFIG.Fights ~= nil and CONFIG.Fights.TargetMode == "Target" then
		return "Target"
	end
	return "Auto"
end

local function targetKey()
	if CONFIG.Fights ~= nil then
		return tostring(CONFIG.Fights.TargetKey or "")
	end
	return ""
end

local function resolveTargetInfo(preferStunned: any)
	local mode = targetMode()
	local key = mode == "Target" and targetKey() or ""
	if mode == "Target" then
		if key == "" then
			return nil, mode, key
		end
		local ok, target = pcall(World.findByKey, key)
		if ok and type(target) == "table" and target.alive == true then
			return target, mode, key
		end
		return nil, mode, key
	end
	local sticky = rt.stickyCharacter
	local ok, target = pcall(World.bestTarget, preferStunned ~= false, sticky)
	if ok and type(target) == "table" then
		return target, mode, key
	end
	if preferStunned ~= false then
		local ok2, fallback = pcall(World.bestTarget, false, sticky)
		if ok2 and type(fallback) == "table" then
			return fallback, mode, key
		end
	end
	return nil, mode, key
end

local function currentContext()
	local me = safeMe()
	local target = resolveTargetInfo(true)
	local enemies = safeEnemies()
	return buildContext(me, target, enemies)
end

local function cancelPlan(now: any, releaseKeys: any)
	restoreAutoRotate()
	state.gen += 1
	rt.runner = nil
	rt.active = nil
	finishEntry(now)
	clearIntent(releaseKeys ~= false)
	rt.faceUntil = 0
end

local function decide(now: any)
	local me = safeMe()
	if me == nil or me.alive ~= true then
		rt.lastTargetName = "none"
		rt.lockCharacter = nil
		if rt.runner ~= nil then
			cancelPlan(now, true)
		end
		return nil, nil
	end
	local target, mode, key = resolveTargetInfo(true)
	local signature = mode .. "|" .. (mode == "Target" and key or "")
	if signature ~= rt.targetSignature then
		rt.targetSignature = signature
		rt.lockCharacter = nil
		if mode == "Auto" then
			rt.stickyCharacter = nil
		end
		if rt.runner ~= nil then
			cancelPlan(now, true)
		end
	end
	local character = nil
	if target ~= nil then
		character = target.character
	end
	if character ~= rt.lockCharacter then
		if rt.runner ~= nil then
			cancelPlan(now, true)
		end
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
		if rt.runner ~= nil then
			cancelPlan(now, true)
		end
		return nil, nil
	end
	if mode == "Auto" then
		rt.stickyCharacter = character
	else
		rt.stickyCharacter = nil
	end
	rt.lastTargetName = tostring(target.label or target.name or "enemy")
	local ctx = buildContext(me, target, rt.enemies)
	local plan = selectPlan(ctx, now)
	if plan == nil then
		return nil, nil
	end
	return plan, ctx
end

local function launchPlan(plan: any, ctx: any, now: any)
	state.gen += 1
	local token = state.gen
	rt.active = plan
	stats.lastPlan = plan.id
	local entry = {
		planId = plan.id,
		ctxKey = ctx.key,
		at = now,
		endedAt = nil,
		attempted = false,
		dealt = 0,
		taken = 0,
		kills = 0,
		deaths = 0,
		role = plan.role,
		maxTime = plan.maxTime or 3.4,
	}
	rt.trail[#rt.trail + 1] = entry
	rt.activeEntry = entry
	if #rt.trail > MAX_TRAIL then
		table.remove(rt.trail, 1)
	end
	local co = coroutine.create(function()
		plan.run(newExecutor(token, entry))
	end)
	rt.runner = { co = co, token = token, wakeAt = now }
end

local function resumeRunner(now: any)
	local r = rt.runner
	if r == nil then
		return
	end
	if r.token ~= state.gen then
		rt.runner = nil
		return
	end
	local ok, wakeAt = coroutine.resume(r.co)
	if not ok then
		pcall(warn, "SigmaAndSkibidiFights brain runner error: " .. tostring(wakeAt))
		cancelPlan(now, true)
		rt.nextDecisionAt = now + hRange(0.08, 0.16)
		return
	end
	if coroutine.status(r.co) == "dead" then
		rt.runner = nil
		rt.active = nil
		finishEntry(now)
		clearIntent(false)
		rt.nextDecisionAt = now + hRange(0.03, 0.08)
	else
		r.wakeAt = tonumber(wakeAt) or now
	end
end

-- ---------------------------------------------------------------------------
-- Perception and session bookkeeping
-- ---------------------------------------------------------------------------
local function perception(now: any)
	local me = safeMe()
	local enemies = safeEnemies()
	rt.enemies = enemies
	local myChar = nil
	local alive = false
	local hp = 0
	if me ~= nil then
		myChar = me.character
		hp = tonumber(me.health) or 0
		alive = me.alive == true and hp > 0
	end
	if alive then
		if rt.wasAlive and rt.lastSelfHealth ~= nil and hp < rt.lastSelfHealth - 0.001 then
			local dmg = rt.lastSelfHealth - hp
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
			cancelPlan(now, true)
		end
	end
	local seen = {}
	for _, e in ipairs(enemies) do
		local ch = e.character
		if ch ~= nil and ch ~= myChar then
			local ehp = tonumber(e.health)
			if ehp ~= nil then
				seen[ch] = true
				local rec = rt.tracked[ch]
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
							local dmg = rec.health - ehp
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
			local hum = rec.humanoid
			local dead = false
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

local function ensureApm(limit: any)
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

local function syncConfig()
	local brainCfg = CONFIG.Brain
	if brainCfg == nil then
		return
	end
	if brainCfg.Training ~= nil then
		state.training = brainCfg.Training == true
	end
	local limit = tonumber(brainCfg.APMLimit) or 320
	if limit < 1 then
		limit = 1
	end
	if apm == nil then
		ensureApm(limit)
	end
	if apm ~= nil and lastApmLimit ~= limit then
		local ok = pcall(function()
			apm:setLimit(limit)
		end)
		if ok then
			lastApmLimit = limit
		end
	end
end

local function onHeartbeat(dt: any)
	local now = nowFn()
	dt = tonumber(dt) or 0
	if dt < 0 then
		dt = 0
	elseif dt > 0.25 then
		dt = 0.25
	end
	syncConfig()
	local enabled = CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true
	if not enabled then
		if rt.sessionActive or rt.runner ~= nil or rt.active ~= nil or #rt.trail > 0 or next(desired) ~= nil or guardDesired then
			cancelPlan(now, true)
			resetSession()
			if dirty then
				Brain.save()
			end
		end
		rt.decideAcc = 0
	else
		rt.sessionActive = true
		applyIntent()
		perception(now)
		flushTrail(now)
		local r = rt.runner
		if r ~= nil then
			if r.token ~= state.gen then
				rt.runner = nil
				finishEntry(now)
			elseif now >= r.wakeAt then
				resumeRunner(now)
			end
		end
		rt.decideAcc += dt
		if rt.decideAcc > DECISION_INTERVAL * 4 then
			rt.decideAcc = DECISION_INTERVAL * 4
		end
		if rt.decideAcc >= DECISION_INTERVAL then
			rt.decideAcc -= DECISION_INTERVAL
			if rt.runner == nil and now >= rt.nextDecisionAt then
				local plan, ctx = decide(now)
				if plan ~= nil and ctx ~= nil then
					local allowed = true
					if humanizeOn() and apm ~= nil then
						local limit = tonumber(CONFIG.Brain.APMLimit) or 320
						if limit < 1 then
							limit = 1
						end
						local cost = math.clamp(tonumber(plan.cost) or 2, 1, 5)
						local okGov, can = pcall(function()
							return apm:tryConsume(cost, now)
						end)
						allowed = okGov and can == true
					end
					if allowed then
						launchPlan(plan, ctx, now)
					end
				end
			end
		end
		if dirty and updatesSinceSave >= math.max(1, math.floor(tonumber(CONFIG.Brain.SaveEvery) or 20)) then
			if not Brain.save() then
				updatesSinceSave = 0
			end
		end
	end
	rt.uiAcc += dt
	if rt.uiAcc >= UPDATE_INTERVAL then
		rt.uiAcc = 0
		local cb = Brain.onUpdate
		if type(cb) == "function" then
			pcall(cb, Brain.getStats())
		end
	end
end

-- ---------------------------------------------------------------------------
-- Aim tick (RenderStepped): human facing with lag, glances, slight overshoot
-- ---------------------------------------------------------------------------
local function legacyAimTick(step: any)
	local target = rt.lockCharacter
	if target == nil or target.Parent == nil then
		return
	end
	local targetRoot = target:FindFirstChild("HumanoidRootPart")
	if targetRoot == nil then
		return
	end
	local targetHumanoid = target:FindFirstChildOfClass("Humanoid")
	if targetHumanoid ~= nil and targetHumanoid.Health <= 0 then
		return
	end
	local targetPos = targetRoot.Position
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		pcall(World.rotateCameraToward, camera, targetPos, 15 * step)
	end
	local myChar = LocalPlayer.Character
	if myChar == nil then
		return
	end
	local myRoot = myChar:FindFirstChild("HumanoidRootPart")
	local myHumanoid = myChar:FindFirstChildOfClass("Humanoid")
	if myRoot == nil or myHumanoid == nil or myHumanoid.Health <= 0 then
		return
	end
	local blockCfg = CONFIG.AutoBlock
	if blockCfg ~= nil and blockCfg.Enabled == true and blockCfg.rotate ~= false and rt.runner == nil and (guardDesired or World.isBlocking(myChar)) then
		return
	end
	local dist = World.flat(targetPos - myRoot.Position).Magnitude
	if dist > 16 then
		return
	end
	if World.isStunned(myChar) then
		return
	end
	pcall(World.rotateRootToward, myChar, targetPos, 22 * step)
end

local function aimTick(dt: any)
	if not state.started then
		return
	end
	local fightCfg = CONFIG.Fights
	if fightCfg == nil or fightCfg.Enabled ~= true or fightCfg.AutoAim == false then
		aim.rootVel = 0
		aim.camVel = 0
		return
	end
	local step = tonumber(dt) or 0.016
	if step < 0.004 then
		step = 0.004
	elseif step > 0.05 then
		step = 0.05
	end
	if fightCfg.HumanAim == false then
		legacyAimTick(step)
		return
	end
	local targetChar = rt.lockCharacter
	local myChar = LocalPlayer.Character
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local myHum = myChar and myChar:FindFirstChildOfClass("Humanoid")
	if targetChar == nil or targetChar.Parent == nil or myRoot == nil or myHum == nil or myHum.Health <= 0 then
		return
	end
	local tRoot = targetChar:FindFirstChild("HumanoidRootPart")
	local tHum = targetChar:FindFirstChildOfClass("Humanoid")
	if tRoot == nil or tHum == nil or tHum.Health <= 0 then
		return
	end
	local now = nowFn()
	if aim.character ~= targetChar then
		aim.character = targetChar
		aim.rootVel = 0
		aim.camVel = 0
		aim.lastRootDelta = 0
		aim.glance = 0
		aim.glanceUntil = 0
		aim.overshootUntil = 0
		local slow = hChance(0.05) and hRange(0.05, 0.10) or 0
		aim.reactAt = now + hRange(HUMAN_AIM.reactMin, HUMAN_AIM.reactMax) + slow
		aim.nextGlanceAt = now + hRange(0.9, 2.2)
	end
	local focused = now < rt.faceUntil
	if (not focused) and now < aim.reactAt then
		aim.rootVel = 0
		return
	end
	local tPos = tRoot.Position
	local tVel = tRoot.AssemblyLinearVelocity
	local lead = focused and 0.055 or 0.035
	local aimPoint = tPos + Vector3.new(tVel.X * lead, math.clamp(tVel.Y * 0.03, -0.35, 0.5), tVel.Z * lead)
	if not focused then
		if now >= aim.nextGlanceAt then
			aim.nextGlanceAt = now + hRange(0.8, 2.0)
			if hChance(HUMAN_AIM.glanceChance) then
				local mag = hRange(0.035, 0.10)
				aim.glance = hChance(0.5) and mag or -mag
				aim.glanceUntil = now + hRange(0.14, 0.30)
			end
		end
		if now >= aim.glanceUntil then
			aim.glance = 0
		end
	else
		aim.glance = 0
	end
	local myPos = myRoot.Position
	local delta = flat(aimPoint - myPos)
	if delta.Magnitude < 0.05 then
		return
	end
	local wanted = math.atan2(-delta.X, -delta.Z)
	local blockCfg = CONFIG.AutoBlock
	local blockAutoRotate = blockCfg ~= nil and blockCfg.Enabled == true and blockCfg.rotate ~= false
	local blockRotating = blockAutoRotate and rt.runner == nil and (guardDesired or World.isBlocking(myChar))
	if (not World.isStunned(myChar)) and (not blockRotating) then
		local rc = myRoot.CFrame
		local lk = flat(rc.LookVector)
		local cur = lk.Magnitude > 1e-4 and math.atan2(-lk.X, -lk.Z) or wanted
		local dRoot = wrapAngle(wanted - cur) + aim.glance
		if aim.overshootUntil > now then
			dRoot += aim.overshoot
		elseif (not focused) and math.abs(dRoot) < 0.055 and math.abs(aim.lastRootDelta) >= 0.055 and hChance(0.22) then
			local s = aim.lastRootDelta >= 0 and 1 or -1
			aim.overshoot = s * hRange(0.025, 0.06)
			aim.overshootUntil = now + hRange(0.07, 0.14)
		end
		local dead = focused and HUMAN_AIM.rootFocusDead or HUMAN_AIM.rootDead
		local speedBonus = 0.6 * math.min(1, tVel.Magnitude / 40)
		local rate = focused and HUMAN_AIM.rootFocusRate or (HUMAN_AIM.rootRate + speedBonus)
		local targetVel = 0
		if math.abs(dRoot) > dead then
			targetVel = math.clamp(dRoot * 9.0, -rate, rate)
		end
		aim.rootVel += (targetVel - aim.rootVel) * math.min(1, step * HUMAN_AIM.accel)
		if math.abs(aim.rootVel) < 0.002 then
			aim.rootVel = 0
		end
		local turn = aim.rootVel * step
		if math.abs(turn) > 0.00004 then
			pcall(World.turnRoot, myChar, turn)
		end
		aim.lastRootDelta = dRoot
	else
		aim.rootVel = 0
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil and not focused then
		local cframe = camera.CFrame
		local cpos = cframe.Position
		local cd = flat(aimPoint - cpos)
		if cd.Magnitude > 0.05 then
			local wYaw = math.atan2(-cd.X, -cd.Z)
			local cl = flat(cframe.LookVector)
			local cYaw = cl.Magnitude > 1e-4 and math.atan2(-cl.X, -cl.Z) or wYaw
			local dCam = wrapAngle(wYaw - cYaw) + aim.glance * 0.5 + math.sin(now * 2.1) * 0.004
			if math.abs(dCam) > HUMAN_AIM.camDead then
				local targetVel = math.clamp(dCam * 4.0, -HUMAN_AIM.camRate, HUMAN_AIM.camRate)
				aim.camVel += (targetVel - aim.camVel) * math.min(1, step * 9)
				if math.abs(aim.camVel) > 0.002 then
					pcall(World.turnCamera, camera, aim.camVel * step)
				end
			else
				aim.camVel *= 0.8
			end
		end
	end
end

-- ---------------------------------------------------------------------------
-- Persistence
-- ---------------------------------------------------------------------------
local function fsFunction(name: any)
	local ok, fn = pcall(function()
		local env = _G
		if type(env) == "table" then
			local f = env[name]
			if type(f) == "function" then
				return f
			end
		end
		if type(getgenv) == "function" then
			local g = getgenv()
			if type(g) == "table" then
				local f = g[name]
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

local function buildPayload()
	return {
		version = 2,
		updatedAt = os.time(),
		contexts = bandit.contexts,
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

local function applyLoaded(decoded: any)
	if type(decoded) ~= "table" then
		return false
	end
	local newContexts = {}
	local rawContexts = decoded.contexts
	if type(rawContexts) == "table" then
		local contextCount = 0
		for key, plans in pairs(rawContexts) do
			if contextCount >= MAX_CONTEXTS then
				break
			end
			if type(key) == "string" and #key > 0 and #key <= 24 and type(plans) == "table" then
				local clean = {}
				local any = false
				for planId, entry in pairs(plans) do
					if type(planId) == "string" and PLAN_BY_ID[planId] ~= nil and type(entry) == "table" then
						local n = tonumber(entry.n)
						local mean = tonumber(entry.mean)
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
	end
	local newStats = defaultStats()
	local rawStats = decoded.stats
	if type(rawStats) == "table" then
		for _, field in ipairs(NUMERIC_STATS) do
			local v = tonumber(rawStats[field])
			if v ~= nil and v == v and v ~= math.huge and v ~= -math.huge then
				newStats[field] = v
			end
		end
		if type(rawStats.lastPlan) == "string" and #rawStats.lastPlan > 0 and #rawStats.lastPlan <= 64 then
			newStats.lastPlan = rawStats.lastPlan
		end
	end
	for _, field in ipairs({ "fights", "wins", "losses", "kills", "deaths", "rewardCount" }) do
		local v = newStats[field]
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
	bandit.contexts = newContexts
	stats = newStats
	return true
end

local function readSave(path: any)
	local readFn = fsFunction("readfile")
	if readFn == nil then
		return nil
	end
	local isFn = fsFunction("isfile")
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

-- ---------------------------------------------------------------------------
-- Public API
-- ---------------------------------------------------------------------------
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
	heartbeatConn = RunService.Heartbeat:Connect(onHeartbeat)
	renderConn = RunService.RenderStepped:Connect(aimTick)
end

function Brain.stop()
	local now = nowFn()
	if heartbeatConn ~= nil then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if renderConn ~= nil then
		renderConn:Disconnect()
		renderConn = nil
	end
	state.started = false
	if CONFIG.Fights ~= nil then
		CONFIG.Fights.Enabled = false
	end
	cancelPlan(now, true)
	resetSession()
	aim.character = nil
	rt.uiAcc = 0
	if dirty then
		Brain.save()
	end
end

function Brain.setEnabled(value: any)
	local on = value == true
	if CONFIG.Fights ~= nil then
		CONFIG.Fights.Enabled = on
	end
	if on then
		if not state.started then
			Brain.start()
		end
	else
		local now = nowFn()
		cancelPlan(now, true)
		resetSession()
		if dirty then
			Brain.save()
		end
	end
end

function Brain.setTraining(value: any)
	local on = value == true
	state.training = on
	if CONFIG.Brain ~= nil then
		CONFIG.Brain.Training = on
	end
end

function Brain.isEnabled()
	return CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true
end

function Brain.isTraining()
	return state.training == true
end

function Brain.setTargetMode(mode: any, key: any, label: any)
	local targetModeValue = "Auto"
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
	local now = nowFn()
	cancelPlan(now, true)
	rt.lockCharacter = nil
	rt.stickyCharacter = nil
	rt.targetSignature = targetModeValue .. "|" .. (targetModeValue == "Target" and tostring(key or "") or "")
	rt.lastTargetName = "none"
	aim.character = nil
	return targetModeValue
end

function Brain.resetLearning()
	cancelPlan(nowFn(), true)
	resetSession()
	bandit.contexts = {}
	stats = defaultStats()
	updatesSinceSave = 0
	dirty = true
	Brain.save()
end

function Brain.save()
	local writeFn = fsFunction("writefile")
	if writeFn == nil then
		return false
	end
	local okEnc, encoded = pcall(function()
		return HttpService:JSONEncode(buildPayload())
	end)
	if not okEnc or type(encoded) ~= "string" then
		return false
	end
	local makeFn = fsFunction("makefolder")
	if makeFn ~= nil then
		pcall(makeFn, FOLDER)
	end
	local okWrite = pcall(writeFn, SAVE_PATH, encoded)
	if okWrite then
		dirty = false
		updatesSinceSave = 0
		stats.updatedAt = os.time()
		return true
	end
	return false
end

function Brain.load()
	local decoded = readSave(SAVE_PATH)
	if decoded == nil then
		decoded = readSave(LEGACY_PATH)
	end
	if decoded == nil then
		return false
	end
	local changed = applyLoaded(decoded)
	if changed then
		dirty = false
		updatesSinceSave = 0
	end
	return changed
end

function Brain.isBusy()
	return rt.runner ~= nil or rt.active ~= nil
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
	}
end

function Brain.getPlanScores()
	local now = nowFn()
	local ctx = currentContext()
	local cxt = bandit.contexts[ctx.key]
	local totalN = ctxTotal(cxt)
	local c = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.06, 0, 3)
	local out = {}
	for _, plan in ipairs(PLANS) do
		local entry = nil
		if type(cxt) == "table" then
			entry = cxt[plan.id]
		end
		local plays = 0
		local mean = 0
		if type(entry) == "table" then
			plays = tonumber(entry.n) or 0
			mean = tonumber(entry.mean) or 0
		end
		out[#out + 1] = {
			id = plan.id,
			name = plan.name,
			plays = plays,
			mean = mean,
			ucb = ucbScore(entry, totalN, c),
			eligible = planEligible(plan, ctx, now),
		}
	end
	return out
end

SSF.Brain = Brain
end

-- module: gui.luau
do
-- Gui: blackflash-style control panel for SigmaAndSkibidi Fights
local Gui: any = {}

local PAL: any = {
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

local FONT_HEAD = "__ssf_head"
local FONT_BODY = "__ssf_body"
local FONT_BOLD = "__ssf_bold"

local RAJDHANI = (function(): Enum.Font?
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

local function resolveFont(marker: string): (Enum.Font, Enum.FontWeight?)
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

local TWEEN_PRESS = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_UP = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_FAST = TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_MED = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local TWEEN_PAGE = TweenInfo.new(0.22, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
local TWEEN_NAV = TweenInfo.new(0.24, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)

local PAGE_ORDER = { home = 1, main = 2, block = 3, brain = 4, settings = 5 }
local PAGE_Y = { home = 42, main = 92, block = 142, brain = 192, settings = 242 }

local KEY_LABELS = {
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

local TARGET_NAMES = {
	Toggle = "Toggle Engine",
	Gui = "Show / Hide GUI",
	AutoBlock = "Auto Block",
}

local RESERVED_KEYS = {
	[Enum.KeyCode.Unknown] = true,
	[Enum.KeyCode.Escape] = true,
	[Enum.KeyCode.F] = true,
	[Enum.KeyCode.LeftShift] = true,
	[Enum.KeyCode.RightShift] = true,
}

local function keyLabel(name: any): string
	if type(name) ~= "string" or name == "" then
		return "--"
	end
	local mapped = KEY_LABELS[name]
	if mapped then
		return mapped
	end
	return name
end

local function targetName(target: string): string
	return TARGET_NAMES[target] or target
end

local function pingMilliseconds(): number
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
			local n = tonumber(value)
			if n then
				return math.max(0, math.floor(n + 0.5))
			end
		end
	end
	return 0
end

local function pingColor(ms: number): Color3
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

local function pingText(ms: number): string
	if ms <= 0 then
		return "-- ms"
	end
	return string.format("%d ms", ms)
end

local function formatReward(value: any): string
	local n = tonumber(value) or 0
	if math.abs(n) < 0.005 then
		n = 0
	end
	return string.format("%+.2f", n)
end

local function formatCount(value: any): string
	local n = tonumber(value) or 0
	if math.abs(n) >= 1000000 then
		return string.format("%.2fM", n / 1000000)
	end
	if math.abs(n) >= 10000 then
		return string.format("%.1fK", n / 1000)
	end
	return tostring(math.floor(n + 0.5))
end

local function roundValue(value: any): number
	local n = tonumber(value) or 0
	if n >= 0 then
		return math.floor(n + 0.5)
	end
	return -math.floor(-n + 0.5)
end

local function truncate(text: string, limit: number): string
	if #text <= limit then
		return text
	end
	return string.sub(text, 1, math.max(0, limit - 3)) .. "..."
end

local function new(className: string, props: any?, parent: Instance?): any
	local inst: any = Instance.new(className)
	local target = parent
	if props then
		local hasWeight = props.FontWeight ~= nil
		for k, v in pairs(props) do
			if k ~= "Parent" then
				if k == "Font" and type(v) == "string" then
					local font, weight = resolveFont(v)
					inst.Font = font
					if weight ~= nil and not hasWeight then
						pcall(function()
							inst.FontWeight = weight
						end)
					end
				else
					local ok = pcall(function()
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

local function rounded(inst: Instance, radius: number): any
	return new("UICorner", { CornerRadius = UDim.new(0, radius) }, inst)
end

local function stroke(inst: Instance, color: Color3, thickness: number?, transparency: number?): any
	return new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
	}, inst)
end

local function paintGradient(inst: Instance, colorA: Color3, colorB: Color3, rotation: number?): any
	return new("UIGradient", {
		Color = ColorSequence.new(colorA, colorB),
		Rotation = rotation or 0,
	}, inst)
end

local function padding(inst: Instance, left: number, right: number, top: number?, bottom: number?): any
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, left),
		PaddingRight = UDim.new(0, right),
		PaddingTop = UDim.new(0, top or 0),
		PaddingBottom = UDim.new(0, bottom or 0),
	}, inst)
end

local function makeLabel(props: any?): any
	local base: any = {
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

local function makeButton(props: any?): any
	local base: any = {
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

local function track(ctx: any, signal: any, callback: any): any
	local connection = signal:Connect(callback)
	ctx.connections[#ctx.connections + 1] = connection
	return connection
end

local function addRefresher(ctx: any, fn: any)
	ctx.refreshers[#ctx.refreshers + 1] = fn
end

local function addSheen(ctx: any, parent: Instance, zIndex: number, radius: number): any
	local sheen = new("Frame", {
		Name = "Sheen",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(1, 1),
		Size = UDim2.new(1, -2, 1, -2),
		ZIndex = zIndex,
	}, parent)
	rounded(sheen, math.max(1, radius - 2))
	local sheenGradient = new("UIGradient", {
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

local function makePanel(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any?): any
	opts = opts or {}
	local tinted = opts.tinted == true
	local radius = opts.radius or 8
	local zIndex = opts.zIndex or 1
	local frame = new("Frame", {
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

local function addRail(parent: Instance, height: number): any
	local rail = new("Frame", {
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

local function addDivider(parent: Instance, x: number, y: number, w: number, color: Color3?): any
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

local function makeIcon(parent: Instance, x: number, y: number, size: number, text: string, accent: boolean, radius: number?): any
	local frame = new("Frame", {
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

local function attachPress(ctx: any, button: any): any
	local scale = new("UIScale", { Scale = 1 }, button)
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
local function makeSwitch(ctx: any, parent: Instance, x: number, y: number, opts: any?): any
	opts = opts or {}
	local w = opts.w or 68
	local h = opts.h or 32
	local knobSize = opts.knob or (h - 6)
	local offX = opts.offX or 3
	local onX = opts.onX or (w - knobSize - 3)
	local zIndex = opts.zIndex or 5
	local on = opts.on == true
	local hover = false

	local button = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 0,
		ZIndex = zIndex,
		Text = "",
	})
	rounded(button, h / 2)
	local buttonStroke = stroke(button, PAL.Stroke, 1)
	local knob = new("Frame", {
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

	local function apply(animate: boolean)
		local bgColor = PAL.SurfaceHi
		local strokeColor = PAL.Stroke
		local knobColor = PAL.Muted
		if on then
			bgColor = hover and PAL.AccentHover or PAL.Accent
			strokeColor = hover and PAL.Text or PAL.AccentHover
			knobColor = PAL.Text
		else
			bgColor = hover and PAL.SurfaceTop or PAL.SurfaceHi
			strokeColor = hover and PAL.Muted or PAL.Stroke
			knobColor = PAL.Muted
		end
		local knobPos = UDim2.fromOffset(on and onX or offX, (h - knobSize) / 2)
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
			local nextValue = value == true
			if nextValue == on then
				return
			end
			on = nextValue
			apply(animate == true)
		end,
	}
end

local function makeMiniToggle(ctx: any, parent: Instance, x: number, y: number, width: number, text: string, subText: string?, getter: any, setter: any, opts: any?): any
	opts = opts or {}
	local compact = opts.compact == true
	local rootHeight = opts.height or (compact and 22 or 27)
	local root = new("Frame", {
		Name = opts.name or "MiniToggle",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, rootHeight),
		ZIndex = 5,
	}, parent)

	local swW = opts.switchW or (compact and 40 or 44)
	local swH = opts.switchH or (compact and 20 or 22)
	local knob = opts.knob or (compact and 14 or 16)
	local sw = makeSwitch(ctx, root, 0, compact and 1 or 0, {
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

	local labelX = swW + 8
	local labelTop = compact and 2 or 0
	local labelButton = makeButton({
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

	local function toggleFromLabel()
		local nextValue = not (getter() == true)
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

	local function refresh()
		sw.set(getter() == true, false)
	end
	addRefresher(ctx, refresh)

	return { root = root, switch = sw, refresh = refresh }
end

local function makeSlider(ctx: any, parent: Instance, x: number, y: number, w: number, opts: any?): any
	opts = opts or {}
	local minValue = tonumber(opts.min) or 0
	local maxValue = tonumber(opts.max) or 1
	if maxValue <= minValue then
		maxValue = minValue + 1
	end
	local step = tonumber(opts.step) or ((maxValue - minValue) / 100)
	if step <= 0 then
		step = (maxValue - minValue) / 100
	end
	local labelH = opts.labelH or 12
	local height = opts.height or 28
	local stageH = opts.stageH or (height - labelH)
	local labelSize = opts.labelSize or 8
	local valueSize = opts.valueSize or 12
	local knobSize = opts.knob or 12
	local valueW = opts.valueW or 82

	local root = new("Frame", {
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
	local valueLabel = makeLabel({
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

	local stage = new("Frame", {
		Name = "Stage",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, labelH),
		Size = UDim2.fromOffset(w, stageH),
		ZIndex = 6,
	}, root)
	local trackY = math.floor((stageH - 4) / 2)
	local trackBar = new("Frame", {
		Name = "Track",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, trackY),
		Size = UDim2.fromOffset(w, 4),
		ZIndex = 6,
	}, stage)
	rounded(trackBar, 2)
	local fill = new("Frame", {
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
	local knob = new("Frame", {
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

	local hit = makeButton({
		Parent = stage,
		Position = UDim2.fromOffset(0, -2),
		Size = UDim2.fromOffset(w, stageH + 4),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
	})

	local function clampValue(v: number): number
		return math.clamp(v, minValue, maxValue)
	end
	local function snap(v: number): number
		local snapped = math.floor((clampValue(v) - minValue) / step + 0.5) * step + minValue
		return clampValue(snapped)
	end
	local function formatValue(v: number): string
		if opts.format then
			return tostring(opts.format(v))
		end
		return tostring(v)
	end

	local value = snap(tonumber(opts.value) or minValue)
	local function paint()
		local fraction = (value - minValue) / (maxValue - minValue)
		fill.Size = UDim2.new(fraction, 0, 0, 4)
		knob.Position = UDim2.new(fraction, 0, 0.5, 0)
		valueLabel.Text = formatValue(value)
	end
	paint()

	local dragging = false
	local function setFromPointer(pointerX: number)
		local absX = hit.AbsolutePosition.X
		local absW = hit.AbsoluteSize.X
		if absW <= 0 then
			return
		end
		local fraction = math.clamp((pointerX - absX) / absW, 0, 1)
		local nextValue = snap(minValue + fraction * (maxValue - minValue))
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

	local function setValue(nextValue: any)
		local snapped = snap(tonumber(nextValue) or minValue)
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

local function makeChoiceChip(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, getActive: any, onClick: any): any
	local hover = false
	local button = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		Font = FONT_BOLD,
		Text = text,
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 5,
	})
	rounded(button, 5)
	local buttonStroke = stroke(button, PAL.Stroke, 1)
	attachPress(ctx, button)

	local function paint()
		local active = getActive() == true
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

local function makeActionButton(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, text: string, styleName: string, onClick: any, opts: any?): any
	opts = opts or {}
	local styles: any = {
		default = { bg = PAL.Raised, border = PAL.Stroke, text = PAL.Text, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
		accent = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		primary = { bg = PAL.Accent, border = PAL.AccentHover, text = PAL.Text, hoverBg = PAL.AccentHover, hoverBorder = PAL.Text, hoverText = PAL.Text },
		danger = { bg = PAL.AccentTint, border = PAL.AccentDeep, text = PAL.AccentSoft, hoverBg = PAL.AccentDeep, hoverBorder = PAL.Accent, hoverText = PAL.Text },
		ghost = { bg = PAL.SurfaceHi, border = PAL.Stroke, text = PAL.Muted, hoverBg = PAL.RaisedHover, hoverBorder = PAL.Muted, hoverText = PAL.Text },
	}
	local style = styles[styleName] or styles.default
	local hover = false
	local button = makeButton({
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
	local buttonStroke = stroke(button, style.border, 1)
	local label = makeLabel({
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

	local function paint(animate: boolean)
		local bg = hover and style.hoverBg or style.bg
		local border = hover and style.hoverBorder or style.border
		local txt = hover and style.hoverText or style.text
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

local function makeKeybindButton(ctx: any, parent: Instance, x: number, y: number, w: number, h: number, opts: any): any
	opts = opts or {}
	local fontSize = opts.fontSize or 16
	local hover = false
	local button = makeButton({
		Parent = parent,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = PAL.Raised,
		BackgroundTransparency = 0,
		ZIndex = 5,
		Text = "",
	})
	rounded(button, 6)
	local buttonStroke = stroke(button, PAL.Stroke, 1)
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
	local label = makeLabel({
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

	local function refresh()
		local state = "idle"
		if opts.getState then
			state = opts.getState()
		end
		local capturing = state == "capturing"
		local active = state == "active" or state == "on"
		local text = opts.getText and opts.getText() or "--"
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

local function notify(ctx: any, message: string, color: Color3?)
	if not ctx.toastLabel or ctx.destroyed then
		return
	end
	ctx.toastLabel.Text = message
	ctx.toastLabel.TextColor3 = color or PAL.AccentSoft
	ctx.toastLabel.Visible = true
	ctx.toastExpires = os.clock() + 2.4
end

local function finishCapture(ctx: any)
	if ctx.captureTarget ~= nil then
		ctx.captureTarget = nil
		ctx.captureLockUntil = os.clock() + 0.35
	end
end

local function cancelCapture(ctx: any)
	finishCapture(ctx)
end

local function toggleCapture(ctx: any, target: string)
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

local function validateCapture(ctx: any, target: string, key: any): (boolean, string?)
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

local function handleCaptureInput(ctx: any, inputObject: any): boolean
	local target = ctx.captureTarget
	if target == nil then
		return false
	end
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return true
	end
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	local key = inputObject.KeyCode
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

local function pageHeader(ctx: any, page: Instance, index: string, title: string, subtitle: string)
	local tick = new("Frame", {
		Name = "Tick",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(24, 18),
		Size = UDim2.fromOffset(3, 38),
		ZIndex = 4,
	}, page)
	rounded(tick, 1)
	paintGradient(tick, PAL.AccentHover, PAL.AccentDeep, 90)
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(40, 8),
		Size = UDim2.fromOffset(440, 12),
		Font = FONT_BOLD,
		Text = index .. "  " .. subtitle,
		TextColor3 = PAL.AccentSoft,
		TextSize = 9,
		ZIndex = 5,
	})
	makeLabel({
		Parent = page,
		Position = UDim2.fromOffset(40, 17),
		Size = UDim2.fromOffset(400, 42),
		Font = FONT_HEAD,
		Text = title,
		TextColor3 = PAL.Text,
		TextSize = 32,
		ZIndex = 5,
	})
	local rule = new("Frame", {
		Name = "Rule",
		Active = false,
		BackgroundColor3 = PAL.Edge,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(24, 68),
		Size = UDim2.fromOffset(640, 1),
		ZIndex = 4,
	}, page)
	new("UIGradient", {
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(1, 1),
		}),
	}, rule)
end

local function makePage(ctx: any, id: string): any
	local page = new("Frame", {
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
local function readBrainStats(ctx: any): any
	if ctx.api and ctx.api.brain and type(ctx.api.brain.getStats) == "function" then
		local ok, res = pcall(ctx.api.brain.getStats)
		if ok and type(res) == "table" then
			return res
		end
	end
	return {}
end

local function makeStatRow(parent: Instance, y: number, text: string, valueX: number, valueW: number, valueSize: number?, captionX: number?, captionW: number?): any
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

local function executorGlobal(name: string): any
	local globalTable: any = _G
	local direct = globalTable[name]
	if direct ~= nil then
		return direct
	end
	local sharedTable: any = shared
	local sharedValue = sharedTable[name]
	if sharedValue ~= nil then
		return sharedValue
	end
	local getgenvRaw = rawget(_G, "getgenv")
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

local function encodeQueryValue(text: any): string
	local ok, encoded = pcall(function()
		return HttpService:UrlEncode(tostring(text))
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return tostring(text)
end

local function httpGetText(url: string): string?
	local requestFn = executorGlobal("request")
	if type(requestFn) == "function" then
		local ok, response = pcall(requestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body = data.Body or data.body
			if type(body) == "string" and #body > 0 then
				return body
			end
		end
	end
	local httpRequestFn = executorGlobal("http_request")
	if type(httpRequestFn) == "function" then
		local ok, response = pcall(httpRequestFn, { Url = url, Method = "GET" })
		if ok and type(response) == "table" then
			local data: any = response
			local body = data.Body or data.body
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

local function decodeJsonText(text: string?): any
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

local function serverListFromText(decoded: any): any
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

local function regionFromServerEntry(entry: any): (string?, string?)
	if type(entry) ~= "table" then
		return nil, nil
	end
	local data: any = entry
	local city = data.city
	local countryCode = data.region_code or data.country_code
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

local function jobIdFromEntry(entry: any): string?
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
		local value = data[key]
		if type(value) == "string" and #value > 8 then
			return value
		end
	end
	if type(data.server) == "table" then
		return jobIdFromEntry(data.server)
	end
	return nil
end

local function findHopCandidate(): (string?, string?)
	local placeId = tostring(game.PlaceId)
	local currentJob = game.JobId
	if type(currentJob) ~= "string" or #currentJob == 0 then
		return nil, "No live server"
	end
	local detailsUrl = "https://apis.rovalra.com/v1/servers/details?place_id=" .. placeId .. "&server_ids=" .. encodeQueryValue(currentJob)
	local details = decodeJsonText(httpGetText(detailsUrl))
	local detailsList = serverListFromText(details)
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
		local regionUrl = "https://apis.rovalra.com/v1/servers/region?place_id=" .. placeId .. "&limit=100&city=" .. encodeQueryValue(city)
		if countryCode ~= nil and #countryCode == 2 then
			regionUrl = regionUrl .. "&country=" .. encodeQueryValue(countryCode)
		end
		regionUrl = regionUrl .. "&cursor=0"
		local regionList = serverListFromText(decodeJsonText(httpGetText(regionUrl)))
		if type(regionList) == "table" then
			local list: any = regionList
			for _, entry in ipairs(list) do
				local id = jobIdFromEntry(entry)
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
	local publicUrl = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?limit=100&sortOrder=Asc&excludeFullGames=true"
	local publicList = serverListFromText(decodeJsonText(httpGetText(publicUrl)))
	if type(publicList) == "table" then
		local list: any = publicList
		for _, entry in ipairs(list) do
			local id = jobIdFromEntry(entry)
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

local function rejoinCurrentServer(): (boolean, string)
	local jobId = game.JobId
	if type(jobId) ~= "string" or #jobId == 0 then
		return false, "No live server"
	end
	local ok = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, jobId, LocalPlayer)
	end)
	if not ok then
		return false, "Rejoin failed"
	end
	return true, "Rejoining current server"
end

local function hopToFreshServer(): (boolean, string)
	local okFind, candidate, info = pcall(findHopCandidate)
	if not okFind then
		return false, "Region lookup failed"
	end
	if type(candidate) ~= "string" or #candidate == 0 then
		return false, tostring(info or "No servers found")
	end
	local regionText = type(info) == "string" and info or "public"
	local okTeleport = pcall(function()
		TeleportService:TeleportToPlaceInstance(game.PlaceId, candidate, LocalPlayer)
	end)
	if not okTeleport then
		return false, "Hop failed"
	end
	return true, "Hopping to " .. regionText
end

local function buildHome(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "01", "HOME", "OVERVIEW")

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
	local playerCountLabel = makeLabel({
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

	local banner = makePanel(ctx, page, 24, 82, 640, 150, { tinted = true, radius = 9 })
	addRail(banner, 150)

	local eyebrow = new("Frame", {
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
	local metricDefs = {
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
	local metricValues = {}
	for metricIndex, metric in ipairs(metricDefs) do
		local metricY = 34 + (metricIndex - 1) * 28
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
	local profilePingLabel = makeLabel({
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
	local heroTitle = makeLabel({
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
	local flashRule = new("Frame", {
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
	local stateChip = new("Frame", {
		Name = "StateChip",
		Active = false,
		BackgroundColor3 = PAL.BaseDeep,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(20, 124),
		Size = UDim2.fromOffset(216, 20),
		ZIndex = 4,
	}, banner)
	rounded(stateChip, 5)
	local stateChipStroke = stroke(stateChip, PAL.StrokeSoft, 1)
	local stateDot = new("Frame", {
		Name = "Dot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(9, 7),
		Size = UDim2.fromOffset(6, 6),
		ZIndex = 5,
	}, stateChip)
	rounded(stateDot, 3)
	local stateLabel = makeLabel({
		Parent = stateChip,
		Position = UDim2.fromOffset(22, 4),
		Size = UDim2.fromOffset(188, 12),
		Font = FONT_BOLD,
		Text = "AUTO FIGHT : OFF",
		TextColor3 = PAL.Muted,
		TextSize = 9,
		ZIndex = 5,
	})

	local serverCard = makePanel(ctx, page, 24, 248, 392, 126, { radius = 8 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(16, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(39, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "SERVER CONTROL", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = serverCard, Position = UDim2.fromOffset(286, 15), Size = UDim2.fromOffset(90, 11), Font = FONT_BOLD, Text = "SHORTCUTS", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(serverCard, 16, 38, 360)

	local function makeCommandRow(x: number, y: number, w: number, title: string, sub: string, onClick: any): any
		local button = makeButton({
			Parent = serverCard,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(w, 34),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 5,
		})
		rounded(button, 6)
		local buttonStroke = stroke(button, PAL.StrokeSoft, 1)
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 4), Size = UDim2.fromOffset(260, 13), Font = FONT_BOLD, Text = title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 6 })
		makeLabel({ Parent = button, Position = UDim2.fromOffset(14, 17), Size = UDim2.fromOffset(260, 12), Font = FONT_BODY, Text = sub, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 6 })
		local arrow = makeLabel({ Parent = button, Position = UDim2.fromOffset(w - 28, 7), Size = UDim2.fromOffset(16, 18), Font = FONT_HEAD, Text = ">", TextColor3 = PAL.Dim, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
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

	local rejoinButton = makeCommandRow(16, 46, 360, "REJOIN SERVER", "Reset session state", function()
		local ok, message = rejoinCurrentServer()
		if ok then
			notify(ctx, message, PAL.AccentSoft)
		else
			notify(ctx, message, PAL.Ember)
		end
	end)
	local hopButton = makeCommandRow(16, 84, 360, "SERVER HOP", "Move to a fresh server", function()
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

	local liveCard = makePanel(ctx, page, 432, 248, 232, 126, { radius = 8 })
	local liveRing = new("Frame", {
		Name = "LiveRing",
		Active = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(13, 50),
		Size = UDim2.fromOffset(13, 13),
		ZIndex = 5,
	}, liveCard)
	rounded(liveRing, 7)
	local liveRingStroke = stroke(liveRing, PAL.AccentDeep, 1, 0.45)
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(14, 13), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = liveCard, Position = UDim2.fromOffset(38, 10), Size = UDim2.fromOffset(170, 20), Font = FONT_HEAD, Text = "LIVE STATUS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(liveCard, 14, 38, 204)
	local liveDot = new("Frame", {
		Name = "LiveDot",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, 53),
		Size = UDim2.fromOffset(7, 7),
		ZIndex = 5,
	}, liveCard)
	rounded(liveDot, 4)
	local liveStatusLabel = makeLabel({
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
	local liveEcho = makeLabel({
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

	local creditsCard = makePanel(ctx, page, 24, 386, 640, 146, { radius = 8 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(20, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(38, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "CREDITS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = creditsCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 12), Font = FONT_BOLD, Text = "CONTRIBUTORS", TextColor3 = PAL.Dim, TextSize = 9, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(creditsCard, 16, 36, 608)

	local credits = {
		{ role = "OWNER", name = "@amysteryman765", sub = "Creator", initial = "A", tint = Color3.fromRGB(255, 70, 86) },
		{ role = "HELPER", name = "DeepSeek V4.1", sub = "Script helper", initial = "D", tint = Color3.fromRGB(108, 132, 244) },
		{ role = "TESTER", name = "@drunkborne", sub = "Testing", initial = "T", tint = Color3.fromRGB(224, 158, 82) },
		{ role = "MIT", name = "Ayer @aristooey", sub = "Auto Block: Original work by Ayer (@aristooey)", initial = "M", tint = Color3.fromRGB(70, 184, 154) },
	}
	for creditIndex, info in ipairs(credits) do
		local column = (creditIndex - 1) % 2
		local row = math.floor((creditIndex - 1) / 2)
		local x = 16 + column * 308
		local y = 44 + row * 46
		local avatar = new("Frame", {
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
		local fightOn = config.Fights.Enabled == true
		local blockOn = config.AutoBlock.Enabled == true
		local trainingOn = config.Brain.Training == true
		local brain = readBrainStats(ctx)

		local playerCount = 0
		local okPlayers, list = pcall(function()
			return Players:GetPlayers()
		end)
		if okPlayers and type(list) == "table" then
			playerCount = #list
		end
		local maxPlayers = Players.MaxPlayers
		if not maxPlayers or maxPlayers <= 0 then
			maxPlayers = 15
		end
		playerCountLabel.Text = string.format("<font color=\"rgb(242,239,235)\">%d</font><font color=\"rgb(118,122,138)\"> / %d</font>", playerCount, maxPlayers)

		for metricIndex, metric in ipairs(metricDefs) do
			metricValues[metricIndex].Text = metric.get()
		end
		local ms = pingMilliseconds()
		profilePingLabel.Text = pingText(ms)
		profilePingLabel.TextColor3 = pingColor(ms)

		stateLabel.Text = fightOn and "AUTO FIGHT : ON" or "AUTO FIGHT : OFF"
		stateLabel.TextColor3 = fightOn and PAL.Text or PAL.Muted
		stateDot.BackgroundColor3 = fightOn and PAL.Accent or PAL.Dim
		stateChipStroke.Color = fightOn and Color3.fromRGB(120, 34, 46) or PAL.StrokeSoft

		local targetMode = config.Fights.TargetMode == "Target" and "Target" or "Auto"
		local statusText = "Ready"
		local statusColor = PAL.Text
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

		local targetNameText = tostring(brain.target or "none")
		local planText = tostring(brain.activePlan or "none")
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

local function buildMain(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "02", "MAIN", "AUTO FIGHT")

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
	local headerState = makeLabel({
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

	local masterCard = makePanel(ctx, page, 24, 82, 640, 74, { tinted = true, radius = 9 })
	addRail(masterCard, 74)
	makeIcon(masterCard, 16, 17, 40, "AF", true, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(220, 26), Font = FONT_HEAD, Text = "AUTO FIGHT", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(320, 14), Font = FONT_BODY, Text = "Runs the fight brain and humanized auto block together.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 31), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 24), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 25), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch = makeSwitch(ctx, masterCard, 556, 21, {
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

	local openSelector = function() end
	local closeSelector = function() end
	local selectTarget = function(_key: string, _label: string) end

	local targetCard = makePanel(ctx, page, 24, 164, 640, 180, { radius = 8 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "TARGET SELECTOR", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "AUTO OR LOCKED", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(targetCard, 16, 36, 608)

	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(140, 11), Font = FONT_BOLD, Text = "CURRENT TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local modeChip = new("Frame", {
		Name = "ModeChip",
		Active = false,
		BackgroundColor3 = PAL.AccentTint,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(500, 45),
		Size = UDim2.fromOffset(124, 22),
		ZIndex = 5,
	}, targetCard)
	rounded(modeChip, 5)
	local modeChipStroke = stroke(modeChip, PAL.AccentDeep, 1)
	local modeChipLabel = makeLabel({ Parent = modeChip, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_BOLD, Text = "AUTO", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local currentTargetLabel = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 58), Size = UDim2.fromOffset(470, 26), Font = FONT_HEAD, Text = "Nearest Enemy", TextColor3 = PAL.Text, TextSize = 19, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	local currentTargetSub = makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 86), Size = UDim2.fromOffset(608, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = targetCard, Position = UDim2.fromOffset(16, 108), Size = UDim2.fromOffset(300, 11), Font = FONT_BOLD, Text = "SELECT A TARGET", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local selectorButton = makeActionButton(ctx, targetCard, 16, 124, 300, 42, "TARGET SELECTOR", "accent", function()
		openSelector()
	end, { fontSize = 11 })
	local autoButton = makeActionButton(ctx, targetCard, 328, 124, 296, 42, "AUTO", "default", function()
		if type(ctx.api.setTargetMode) == "function" then
			pcall(ctx.api.setTargetMode, "Auto")
		end
		closeSelector()
		if ctx.refreshAll then
			ctx.refreshAll()
		end
	end, { fontSize = 11 })

	local statusCard = makePanel(ctx, page, 24, 358, 640, 92, { radius = 8 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 20), Font = FONT_HEAD, Text = "TARGET STATUS", TextColor3 = PAL.Text, TextSize = 15, ZIndex = 5 })
	makeLabel({ Parent = statusCard, Position = UDim2.fromOffset(480, 14), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "READ ONLY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statusCard, 16, 34, 608)
	local statusModeValue = makeStatRow(statusCard, 44, "MODE", 104, 140, 11, 16, 80)
	local statusEnemiesValue = makeStatRow(statusCard, 66, "ENEMIES", 104, 140, 11, 16, 80)
	local statusTargetValue = makeStatRow(statusCard, 44, "TARGET", 370, 254, 11, 264, 96)
	local statusPlanValue = makeStatRow(statusCard, 66, "ACTIVE PLAN", 370, 254, 11, 264, 96)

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

	local modal = new("Frame", {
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
	local modalPanel = new("Frame", {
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

	local listFrame = new("ScrollingFrame", {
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
	local emptyLabel = makeLabel({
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

	local selectorOpen = false
	local rowCache = {}

	local function paintRow(row: any, hover: boolean)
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

	local function makeRow(key: string)
		local button = makeButton({
			Parent = listFrame,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(512, 48),
			BackgroundColor3 = PAL.Raised,
			BackgroundTransparency = 0,
			ZIndex = 45,
		})
		rounded(button, 6)
		local buttonStroke = stroke(button, PAL.StrokeSoft, 1)
		local avatar = new("Frame", {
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
		local initialLabel = makeLabel({ Parent = avatar, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "?", TextColor3 = PAL.AccentSoft, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 47 })
		local nameLabel = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 7), Size = UDim2.fromOffset(330, 18), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 12, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local subLabel = makeLabel({ Parent = button, Position = UDim2.fromOffset(52, 26), Size = UDim2.fromOffset(380, 13), Font = FONT_BODY, Text = "", TextColor3 = PAL.Muted, TextSize = 9, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 46 })
		local tagLabel = makeLabel({ Parent = button, Position = UDim2.fromOffset(420, 16), Size = UDim2.fromOffset(78, 14), Font = FONT_HEAD, Text = "", TextColor3 = PAL.Muted, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 46 })
		local row: any = {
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
		local fightOn = config.Fights.Enabled == true
		local trainingOn = config.Brain.Training == true
		local locked = config.Fights.TargetMode == "Target"
		local brain = readBrainStats(ctx)

		masterSwitch.set(fightOn, false)
		masterState.Text = fightOn and "ON" or "OFF"
		masterState.TextColor3 = fightOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.Toggle)
		headerState.Text = fightOn and (trainingOn and "TRAINING" or (locked and "LOCKED" or "ARMED")) or "OFFLINE"
		headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim

		if locked then
			local label = tostring(config.Fights.TargetLabel or "")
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
			local liveTarget = tostring(brain.target or "none")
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
		local enemies = tonumber(brain.enemies) or 0
		statusEnemiesValue.Text = enemies == 1 and "1 enemy" or string.format("%d enemies", enemies)
		statusEnemiesValue.TextColor3 = enemies > 0 and PAL.Text or PAL.Dim
		local shownTarget = tostring(brain.target or "none")
		if shownTarget == "" or shownTarget == "none" then
			if locked and tostring(config.Fights.TargetLabel or "") ~= "" then
				shownTarget = "waiting for " .. tostring(config.Fights.TargetLabel)
			else
				shownTarget = "--"
			end
		end
		statusTargetValue.Text = shownTarget
		statusTargetValue.TextColor3 = shownTarget == "--" and PAL.Dim or PAL.Text
		local planText = tostring(brain.activePlan or "none")
		if planText == "" or planText == "none" then
			statusPlanValue.Text = "--"
			statusPlanValue.TextColor3 = PAL.Dim
		else
			statusPlanValue.Text = planText
			statusPlanValue.TextColor3 = PAL.AccentSoft
		end

		modal.Visible = selectorOpen
		if selectorOpen then
			local roster = {}
			if ctx.api and ctx.api.world and type(ctx.api.world.roster) == "function" then
				local okRoster, result = pcall(ctx.api.world.roster)
				if okRoster and type(result) == "table" then
					roster = result
				end
			end
			local seenKeys = {}
			local selectableCount = 0
			local index = 0
			for _, entry in ipairs(roster) do
				local entryType = type(entry)
				if entryType == "table" then
					local key = tostring(entry.key or "")
					if key ~= "" and not seenKeys[key] then
						seenKeys[key] = true
						local row = rowCache[key]
						if row == nil then
							row = makeRow(key)
							rowCache[key] = row
						end
						local kind = tostring(entry.kind or "player")
						local label = tostring(entry.label or "Unknown")
						local selectable = kind ~= "self"
						local active = locked and tostring(config.Fights.TargetKey or "") == key
						local alive = entry.alive == true
						local health = tonumber(entry.health) or 0
						local maxHealth = tonumber(entry.maxHealth) or 0
						local distance = tonumber(entry.distance) or 0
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

local function saveBrainFromGui(ctx: any)
	local saved = false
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

local function formatSeconds(v: number): string
	return string.format("%.2fs", v)
end

local function formatMillis(v: number): string
	return string.format("%.3fs", v)
end

local function formatPct(v: number): string
	return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local function buildBlockHumanLeft(ctx: any, card: any, config: any)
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

local function buildBlockHumanRight(ctx: any, card: any, config: any)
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

local function buildBlockHumanCard(ctx: any, page: any, config: any): any
	local humanCard = makePanel(ctx, page, 24, 390, 640, 140, { radius = 8 })
	makeLabel({ Parent = humanCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(180, 22), Font = FONT_HEAD, Text = "HUMANIZATION", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local defaultsButton = makeActionButton(ctx, humanCard, 438, 7, 74, 22, "DEFAULTS", "default", function()
		local defaults = SSF.Defaults and SSF.Defaults.AutoBlock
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
	local humanSwitch = makeSwitch(ctx, humanCard, 580, 7, {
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

local function buildBlock(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "03", "BLOCK", "HUMANIZED AUTO BLOCK")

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
	local headerState = makeLabel({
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

	local masterCard = makePanel(ctx, page, 24, 82, 640, 70, { tinted = true, radius = 9 })
	addRail(masterCard, 70)
	makeIcon(masterCard, 16, 16, 38, "AB", false, 8)
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 8), Size = UDim2.fromOffset(300, 26), Font = FONT_HEAD, Text = "AUTO BLOCK MASTER", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(310, 14), Font = FONT_BODY, Text = "Humanized reactions adapted from Ayer's M1AutoBlock.", TextColor3 = PAL.Muted, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(386, 29), Size = UDim2.fromOffset(42, 11), Font = FONT_BOLD, Text = "HOTKEY", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
	local keyBadge = new("Frame", { Name = "KeyBadge", Active = false, BackgroundColor3 = PAL.BaseDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(430, 23), Size = UDim2.fromOffset(46, 22), ZIndex = 5 }, masterCard)
	rounded(keyBadge, 4)
	stroke(keyBadge, PAL.StrokeSoft, 1)
	local keyBadgeLabel = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "B", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 6 })
	local masterState = makeLabel({ Parent = masterCard, Position = UDim2.fromOffset(514, 23), Size = UDim2.fromOffset(34, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local masterSwitch = makeSwitch(ctx, masterCard, 556, 19, {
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

	local triggerCard = makePanel(ctx, page, 24, 160, 640, 102, { radius = 8 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BLOCK TRIGGERS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = triggerCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "WHAT TO REACT TO", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(triggerCard, 16, 34, 608)
	local triggers = {
		{ field = "blockM1", label = "M1 PUNCHES" },
		{ field = "blockDash", label = "DASH ATTACKS" },
		{ field = "blockConsecutivePunches", label = "CONSECUTIVE PUNCHES" },
		{ field = "blockLethalWhirlwindStream", label = "WHIRLWIND STREAM" },
		{ field = "blockBindingCloth", label = "BINDING CLOTH" },
	}
	for index, item in ipairs(triggers) do
		local fieldName: string = item.field
		local column = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local cellX = 16 + column * 204
		local cellY = 43 + row * 29
		makeMiniToggle(ctx, triggerCard, cellX, cellY, 192, item.label, nil, function()
			return config.AutoBlock[fieldName] == true
		end, function(on: boolean)
			config.AutoBlock[fieldName] = on == true
		end, { compact = true, labelSize = 9 })
	end

	local behaviorCard = makePanel(ctx, page, 24, 270, 640, 112, { radius = 8 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "BEHAVIOR", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = behaviorCard, Position = UDim2.fromOffset(440, 15), Size = UDim2.fromOffset(184, 11), Font = FONT_BOLD, Text = "DEFENSE LOGIC", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(behaviorCard, 16, 34, 608)
	local behaviorToggles = {
		{ field = "facingCheck", label = "FACING CHECK", sub = "Front arc only" },
		{ field = "autoM1", label = "COUNTER M1", sub = "Reply after block" },
		{ field = "rotate", label = "AUTO ROTATE", sub = "Face the attacker" },
	}
	for index, item in ipairs(behaviorToggles) do
		local fieldName: string = item.field
		local cellX = 16 + (index - 1) * 204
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

	local humanSwitch = buildBlockHumanCard(ctx, page, config)

	addRefresher(ctx, function()
		local autoOn = config.AutoBlock.Enabled == true
		masterSwitch.set(autoOn, false)
		masterState.Text = autoOn and "ON" or "OFF"
		masterState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Muted
		keyBadgeLabel.Text = keyLabel(config.Keys.AutoBlock)
		headerState.Text = autoOn and "ACTIVE" or "OFFLINE"
		headerState.TextColor3 = autoOn and PAL.AccentSoft or PAL.Dim
		humanSwitch.set(config.AutoBlock.Humanize == true, false)
	end)
end
local function buildBrain(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "04", "BRAIN", "SELF-LEARNING FIGHT PLANNER")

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
	local headerState = makeLabel({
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

	local trainingCard = makePanel(ctx, page, 24, 82, 640, 78, { tinted = true, radius = 9 })
	addRail(trainingCard, 78)
	makeIcon(trainingCard, 16, 19, 40, "BR", true, 8)
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 9), Size = UDim2.fromOffset(228, 26), Font = FONT_HEAD, Text = "TRAINING MODE", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(68, 34), Size = UDim2.fromOffset(214, 34), Font = FONT_BODY, Text = "ON updates plan values after every fight. OFF freezes learning.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local trainingState = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(190, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 17, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local trainingSwitch = makeSwitch(ctx, trainingCard, 242, 23, {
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
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 9), Size = UDim2.fromOffset(200, 26), Font = FONT_HEAD, Text = "LEARN FROM ME", TextColor3 = PAL.Text, TextSize = 20, ZIndex = 5 })
	makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(388, 34), Size = UDim2.fromOffset(214, 34), Font = FONT_BODY, Text = "ON records your manual inputs and mines combo rhythms to bias the brain.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	local recState = makeLabel({ Parent = trainingCard, Position = UDim2.fromOffset(510, 25), Size = UDim2.fromOffset(46, 22), Font = FONT_HEAD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local recSwitch = makeSwitch(ctx, trainingCard, 562, 23, {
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

	local tuneCard = makePanel(ctx, page, 24, 168, 640, 110, { radius = 8 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 9), Size = UDim2.fromOffset(220, 22), Font = FONT_HEAD, Text = "LEARNING TUNING", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(480, 15), Size = UDim2.fromOffset(144, 11), Font = FONT_BOLD, Text = "CONFIG.BRAIN", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(tuneCard, 16, 34, 608)

	local tuneColumns = {
		{ field = "LearningRate", label = "LEARNING RATE", min = 0.05, max = 0.9, step = 0.05, format = "%.2f" },
		{ field = "Exploration", label = "EXPLORATION", min = 0, max = 0.3, step = 0.01, format = "%.2f" },
		{ field = "APMLimit", label = "APM LIMIT", min = 60, max = 600, step = 10, format = "%.0f" },
		{ field = "SaveEvery", label = "SAVE EVERY", min = 5, max = 100, step = 1, format = "%.0f" },
	}
	for index, item in ipairs(tuneColumns) do
		local fieldName: string = item.field
		local pattern: string = item.format
		makeSlider(ctx, tuneCard, 16 + (index - 1) * 156, 42, 140, {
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
	makeLabel({ Parent = tuneCard, Position = UDim2.fromOffset(16, 82), Size = UDim2.fromOffset(608, 12), Font = FONT_BODY, Text = "Learning rate scales value updates. Exploration adds controlled variety. APM limit caps humanized actions per minute.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local statsCard = makePanel(ctx, page, 24, 286, 252, 188, { radius = 8 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "LIVE STATS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(160, 14), Size = UDim2.fromOffset(78, 11), Font = FONT_BOLD, Text = "SESSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(statsCard, 14, 33, 224)

	local statDefs = {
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
		local rowY = 40 + (index - 1) * 16
		makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(14, rowY + 3), Size = UDim2.fromOffset(112, 11), Font = FONT_BOLD, Text = item.label, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })
		statLabels[item.key] = makeLabel({ Parent = statsCard, Position = UDim2.fromOffset(112, rowY), Size = UDim2.fromOffset(126, 16), Font = FONT_HEAD, Text = "--", TextColor3 = PAL.Text, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 5 })
	end

	local plansCard = makePanel(ctx, page, 284, 286, 380, 188, { radius = 8 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(170, 22), Font = FONT_HEAD, Text = "PLAN SCORES", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	local contextLabel = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(228, 14), Size = UDim2.fromOffset(138, 11), Font = FONT_BOLD, Text = "CONTEXT 0", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(plansCard, 14, 33, 352)

	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(16, 38), Size = UDim2.fromOffset(120, 10), Font = FONT_BOLD, Text = "PLAN", TextColor3 = PAL.Dim, TextSize = 7, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(166, 38), Size = UDim2.fromOffset(36, 10), Font = FONT_BOLD, Text = "PLAYS", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(204, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "MEAN", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(254, 38), Size = UDim2.fromOffset(48, 10), Font = FONT_BOLD, Text = "UCB", TextColor3 = PAL.Dim, TextSize = 7, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local ROW_COUNT = 18
	local ROW_H = 17
	local planScroll = new("ScrollingFrame", {
		Name = "PlanScores",
		Active = true,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 50),
		Size = UDim2.fromOffset(356, 130),
		CanvasSize = UDim2.new(0, 0, 0, ROW_COUNT * ROW_H + 4),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = PAL.Accent,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ZIndex = 5,
	}, plansCard)

	local planRows = {}
	for index = 1, ROW_COUNT do
		local row = new("Frame", {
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
		local nameLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(5, 2), Size = UDim2.fromOffset(146, 13), Font = FONT_BOLD, Text = "", TextColor3 = PAL.Text, TextSize = 8, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 6 })
		local playsLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(154, 2), Size = UDim2.fromOffset(36, 13), Font = FONT_HEAD, Text = "0", TextColor3 = PAL.Muted, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local meanLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(192, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.Text, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local ucbLabel = makeLabel({ Parent = row, Position = UDim2.fromOffset(242, 2), Size = UDim2.fromOffset(48, 13), Font = FONT_HEAD, Text = "+0.00", TextColor3 = PAL.AccentSoft, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 6 })
		local dot = new("Frame", { Name = "Eligible", Active = false, BackgroundColor3 = PAL.Dim, BorderSizePixel = 0, Position = UDim2.fromOffset(300, 5), Size = UDim2.fromOffset(5, 5), ZIndex = 6 }, row)
		rounded(dot, 3)
		planRows[index] = { root = row, name = nameLabel, plays = playsLabel, mean = meanLabel, ucb = ucbLabel, dot = dot }
	end
	local planEmpty = makeLabel({ Parent = plansCard, Position = UDim2.fromOffset(18, 66), Size = UDim2.fromOffset(330, 28), Font = FONT_BODY, Text = "No plan scores yet. Enable the fight brain to start learning.", TextColor3 = PAL.Dim, TextSize = 9, TextWrapped = true, Visible = false, ZIndex = 7 })

	makeActionButton(ctx, page, 24, 482, 132, 40, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 10 })
	local resetButton = makeActionButton(ctx, page, 164, 482, 148, 40, "RESET LEARNING", "danger", function()
		local now = os.clock()
		if now < (ctx.resetArmedUntil or 0) then
			ctx.resetArmedUntil = 0
			if type(ctx.api.resetBrain) == "function" then
				pcall(ctx.api.resetBrain)
			end
			notify(ctx, "Learning data reset.", PAL.Ember)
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
	local clearButton = makeActionButton(ctx, page, 320, 482, 148, 40, "CLEAR MY INPUTS", "danger", function()
		local now = os.clock()
		if now < (ctx.recorderClearArmedUntil or 0) then
			ctx.recorderClearArmedUntil = 0
			local cleared = true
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
	local actionHint = makeLabel({ Parent = page, Position = UDim2.fromOffset(476, 484), Size = UDim2.fromOffset(188, 36), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Right, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 5 })

	addRefresher(ctx, function()
		local fightOn = config.Fights.Enabled == true
		local trainingOn = config.Brain.Training == true
		trainingSwitch.set(trainingOn, false)
		trainingState.Text = trainingOn and "ON" or "OFF"
		trainingState.TextColor3 = trainingOn and PAL.Success or PAL.Muted

		local recStats: any = {}
		if ctx.api.recorder and type(ctx.api.recorder.getStats) == "function" then
			local okRec, resultRec = pcall(ctx.api.recorder.getStats)
			if okRec and type(resultRec) == "table" then
				recStats = resultRec
			end
		end
		local recorderOn = config.Recorder ~= nil and config.Recorder.Enabled == true
		local recordingNow = recStats.recording == true
		recSwitch.set(recorderOn, false)
		if not recorderOn then
			recState.Text = "OFF"
			recState.TextColor3 = PAL.Muted
		elseif recordingNow then
			recState.Text = "REC"
			recState.TextColor3 = PAL.Success
		else
			recState.Text = "PAUSED"
			recState.TextColor3 = PAL.AccentSoft
		end

		headerState.Text = fightOn and (trainingOn and "TRAINING" or "FIGHTING") or "IDLE"
		headerState.TextColor3 = fightOn and (trainingOn and PAL.Success or PAL.AccentSoft) or PAL.Dim

		if os.clock() < (ctx.resetArmedUntil or 0) then
			resetButton.setText("CONFIRM RESET")
		else
			resetButton.setText("RESET LEARNING")
		end
		if os.clock() < (ctx.recorderClearArmedUntil or 0) then
			clearButton.setText("CONFIRM CLEAR")
		else
			clearButton.setText("CLEAR MY INPUTS")
		end
		local recLine = recorderOn and (recordingNow and "recording" or "paused in fight") or "recorder off"
		actionHint.Text = string.format(
			"%s | %d inputs, %d patterns | %s",
			trainingOn and "Learning ON" or "Learning PAUSED",
			math.floor(tonumber(recStats.events) or 0),
			math.floor(tonumber(recStats.patterns) or 0),
			recLine
		)
		actionHint.TextColor3 = trainingOn and PAL.Success or PAL.Dim

		local stats = readBrainStats(ctx)
		statLabels.fights.Text = tostring(roundValue(stats.fights or 0))
		statLabels.wins.Text = tostring(roundValue(stats.wins or 0))
		statLabels.losses.Text = tostring(roundValue(stats.losses or 0))
		statLabels.kills.Text = tostring(roundValue(stats.kills or 0))
		statLabels.deaths.Text = tostring(roundValue(stats.deaths or 0))
		statLabels.damageDealt.Text = formatCount(stats.damageDealt or 0)
		local avg = tonumber(stats.avgReward) or 0
		statLabels.avgReward.Text = formatReward(avg)
		statLabels.avgReward.TextColor3 = avg > 0 and PAL.Success or (avg < 0 and PAL.AccentSoft or PAL.Text)
		statLabels.contextCount.Text = tostring(roundValue(stats.contextCount or 0))
		local lastPlan = stats.lastPlan
		if type(lastPlan) == "string" and lastPlan ~= "" and lastPlan ~= "none" then
			statLabels.lastPlan.Text = truncate(lastPlan, 16)
			statLabels.lastPlan.TextColor3 = PAL.AccentSoft
		else
			statLabels.lastPlan.Text = "--"
			statLabels.lastPlan.TextColor3 = PAL.Dim
		end
		contextLabel.Text = "CONTEXT " .. tostring(roundValue(stats.contextCount or 0))

		local scores = {}
		if ctx.api.brain and type(ctx.api.brain.getPlanScores) == "function" then
			local okScores, result = pcall(ctx.api.brain.getPlanScores)
			if okScores and type(result) == "table" then
				scores = result
			end
		end
		table.sort(scores, function(a: any, b: any): boolean
			return (tonumber(a.ucb) or 0) > (tonumber(b.ucb) or 0)
		end)
		planEmpty.Visible = #scores == 0
		for index = 1, ROW_COUNT do
			local row = planRows[index]
			local entry = scores[index]
			if entry then
				row.root.Visible = true
				row.root.BackgroundTransparency = index == 1 and 0.78 or 1
				local eligible = entry.eligible == true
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
	end)
end

local function buildSettings(ctx: any, page: any)
	local config = ctx.config
	pageHeader(ctx, page, "05", "SETTINGS", "INPUTS AND INTERFACE")

	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 11), Size = UDim2.fromOffset(170, 12), Font = FONT_BOLD, Text = "BUILD VERSION", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	makeLabel({ Parent = page, Position = UDim2.fromOffset(470, 25), Size = UDim2.fromOffset(170, 24), Font = FONT_HEAD, Text = "v" .. SSF.Version, TextColor3 = PAL.AccentSoft, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })

	local keysCard = makePanel(ctx, page, 24, 82, 640, 164, { radius = 8 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "01", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(200, 22), Font = FONT_HEAD, Text = "KEYBINDS", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(350, 14), Size = UDim2.fromOffset(274, 11), Font = FONT_BOLD, Text = "CLICK A KEYCAP, THEN PRESS A KEY", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(keysCard, 16, 36, 608)

	local keybindDefs = {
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
		local rowY = 46 + (index - 1) * 36
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 2), Size = UDim2.fromOffset(330, 14), Font = FONT_BOLD, Text = item.title, TextColor3 = PAL.Text, TextSize = 10, ZIndex = 5 })
		makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(16, rowY + 17), Size = UDim2.fromOffset(360, 12), Font = FONT_BODY, Text = item.desc, TextColor3 = PAL.Dim, TextSize = 9, ZIndex = 5 })
		local captureHint = makeLabel({ Parent = keysCard, Position = UDim2.fromOffset(380, rowY + 11), Size = UDim2.fromOffset(104, 10), Font = FONT_BOLD, Text = "PRESS A KEY", TextColor3 = PAL.AccentSoft, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, Visible = false, ZIndex = 5 })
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

	local interfaceCard = makePanel(ctx, page, 24, 254, 312, 118, { radius = 8 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "02", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(140, 22), Font = FONT_HEAD, Text = "INTERFACE", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(interfaceCard, 14, 34, 284)
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 44), Size = UDim2.fromOffset(180, 14), Font = FONT_BOLD, Text = "STATUS HUD OVERLAY", TextColor3 = PAL.Text, TextSize = 10, ZIndex = 5 })
	makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 59), Size = UDim2.fromOffset(190, 12), Font = FONT_BODY, Text = "Live status and ping while playing.", TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 6 })
	local hudStateLabel = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(206, 51), Size = UDim2.fromOffset(38, 12), Font = FONT_BOLD, Text = "OFF", TextColor3 = PAL.Muted, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	local hudSwitch = makeSwitch(ctx, interfaceCard, 252, 46, {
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
	local interfaceHint = makeLabel({ Parent = interfaceCard, Position = UDim2.fromOffset(14, 82), Size = UDim2.fromOffset(284, 26), Font = FONT_BODY, Text = "", TextColor3 = PAL.Dim, TextSize = 8, TextWrapped = true, ZIndex = 5 })
	addRefresher(ctx, function()
		local hudOn = ctx.options.hud == true
		hudSwitch.set(hudOn, false)
		hudStateLabel.Text = hudOn and "ON" or "OFF"
		hudStateLabel.TextColor3 = hudOn and PAL.Success or PAL.Muted
		interfaceHint.Text = "GUI key: " .. keyLabel(config.Keys.Gui) .. ". Hidden panel leaves the S&S chip on screen."
	end)

	local licenseCard = makePanel(ctx, page, 344, 254, 320, 118, { radius = 8 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 10), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "03", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(36, 8), Size = UDim2.fromOffset(240, 22), Font = FONT_HEAD, Text = "LICENSE AND CREDITS", TextColor3 = PAL.Text, TextSize = 16, ZIndex = 5 })
	addDivider(licenseCard, 14, 34, 292)
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 43), Size = UDim2.fromOffset(292, 14), Font = FONT_BOLD, Text = "Auto Block: Original work by Ayer (@aristooey)", TextColor3 = PAL.AccentSoft, TextSize = 9, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 60), Size = UDim2.fromOffset(292, 34), Font = FONT_BODY, Text = "M1AutoBlock is used under the MIT License with Attribution Requirement. Source: gitlab.com/aristooey/open-source", TextColor3 = PAL.Muted, TextSize = 8, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	makeLabel({ Parent = licenseCard, Position = UDim2.fromOffset(14, 96), Size = UDim2.fromOffset(292, 12), Font = FONT_BODY, Text = "SigmaAndSkibidi Fights - new build v" .. SSF.Version, TextColor3 = PAL.Dim, TextSize = 8, ZIndex = 5 })

	local sessionCard = makePanel(ctx, page, 24, 380, 640, 130, { radius = 8 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 12), Size = UDim2.fromOffset(22, 16), Font = FONT_HEAD, Text = "04", TextColor3 = PAL.AccentSoft, TextSize = 12, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(40, 8), Size = UDim2.fromOffset(260, 22), Font = FONT_HEAD, Text = "SESSION AND DATA", TextColor3 = PAL.Text, TextSize = 17, ZIndex = 5 })
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(400, 15), Size = UDim2.fromOffset(224, 11), Font = FONT_BOLD, Text = "SAVED BRAIN DATA STAYS ON DISK", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 5 })
	addDivider(sessionCard, 16, 36, 608)
	makeLabel({ Parent = sessionCard, Position = UDim2.fromOffset(16, 45), Size = UDim2.fromOffset(430, 36), Font = FONT_BODY, Text = "Save writes the learning state to SigmaAndSkibidiFights/brain_v2.json when file access is available. Unload stops every module, releases inputs and removes the GUI.", TextColor3 = PAL.Muted, TextSize = 9, TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 5 })
	makeActionButton(ctx, sessionCard, 16, 88, 132, 34, "SAVE BRAIN", "accent", function()
		saveBrainFromGui(ctx)
	end, { fontSize = 9 })
	local unloadButton = makeActionButton(ctx, sessionCard, 160, 88, 152, 34, "UNLOAD SCRIPT", "danger", function()
		local now = os.clock()
		if now < (ctx.unloadArmedUntil or 0) then
			ctx.unloadArmedUntil = 0
			if type(ctx.api.unload) == "function" then
				local okCall = pcall(ctx.api.unload)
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
local function makeNav(ctx: any, sidebar: Instance, def: any, y: number): any
	local active = false
	local hover = false
	local button = makeButton({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, y),
		Size = UDim2.fromOffset(204, 46),
		BackgroundColor3 = PAL.SurfaceHi,
		BackgroundTransparency = 1,
		ZIndex = 5,
	})
	rounded(button, 8)
	local buttonStroke = stroke(button, PAL.Stroke, 1, 1)
	local icon = new("Frame", {
		Name = "Icon",
		Active = false,
		BackgroundColor3 = PAL.SurfaceHi,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 10),
		Size = UDim2.fromOffset(26, 26),
		ZIndex = 6,
	}, button)
	rounded(icon, 6)
	local iconStroke = stroke(icon, PAL.StrokeSoft, 1)
	local iconLabel = makeLabel({
		Parent = icon,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Font = FONT_HEAD,
		Text = def.icon,
		TextColor3 = PAL.Muted,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 7,
	})
	local label = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(48, 5),
		Size = UDim2.fromOffset(122, 20),
		Font = FONT_HEAD,
		Text = def.label,
		TextColor3 = PAL.Muted,
		TextSize = 16,
		ZIndex = 6,
	})
	local subLabel = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(49, 24),
		Size = UDim2.fromOffset(122, 10),
		Font = FONT_BOLD,
		Text = def.sub,
		TextColor3 = PAL.Dim,
		TextSize = 8,
		ZIndex = 6,
	})
	local indexLabel = makeLabel({
		Parent = button,
		Position = UDim2.fromOffset(174, 17),
		Size = UDim2.fromOffset(18, 12),
		Font = FONT_HEAD,
		Text = def.index,
		TextColor3 = PAL.Dim,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Right,
		ZIndex = 6,
	})
	attachPress(ctx, button)

	local function apply()
		local bg = PAL.SurfaceHi
		local bgT = 1
		local stC = PAL.Stroke
		local stT = 1
		local ibg = PAL.SurfaceHi
		local istC = PAL.StrokeSoft
		local iTxt = PAL.Muted
		local lTxt = PAL.Muted
		local sTxt = PAL.Dim
		local nTxt = PAL.Dim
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
		iconLabel.TextColor3 = iTxt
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
			local nextActive = value == true
			if nextActive == active then
				return
			end
			active = nextActive
			hover = false
			apply()
		end,
	}
end

local function updateHud(ctx: any)
	local hudGui = ctx.hudGui
	if not hudGui then
		return
	end
	local hudOn = ctx.options.hud == true
	hudGui.Enabled = hudOn
	if not hudOn then
		return
	end
	local config = ctx.config
	local fightOn = config.Fights.Enabled == true
	local blockOn = config.AutoBlock.Enabled == true
	local trainingOn = config.Brain.Training == true
	local status = "STANDBY"
	if fightOn then
		status = trainingOn and "TRAINING" or "ARMED"
	elseif blockOn then
		status = "BLOCK ONLY"
	end
	local ms = pingMilliseconds()
	local pingStr = pingText(ms)
	if ctx.hudLabel then
		ctx.hudLabel.Text = string.format("<font color=\"#ff3b4b\">*</font>  %s  <font color=\"#ff8288\">|  %s</font>", status, pingStr)
	end
	if ctx.hudShadow then
		ctx.hudShadow.Text = "*  " .. status .. "  |  " .. pingStr
	end
end

local function buildHud(ctx: any)
	local hudGui = new("ScreenGui", {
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
	local pill = new("Frame", {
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
	local pillStroke = stroke(pill, Color3.fromRGB(78, 20, 30), 1)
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
	local label = new("TextLabel", {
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

local function computeFitScale(ctx: any)
	local size = ctx.screenGui.AbsoluteSize
	local vx = size.X > 0 and size.X or 1280
	local vy = size.Y > 0 and size.Y or 720
	ctx.fitScale = math.clamp(math.min((vx - 16) / 920, (vy - 16) / 600), 0.4, 1)
	return ctx.fitScale
end

local function viewportSize(ctx: any): (number, number)
	local size = ctx.screenGui.AbsoluteSize
	local vx = size.X > 0 and size.X or 1280
	local vy = size.Y > 0 and size.Y or 720
	return vx, vy
end

local function clampChipPosition(ctx: any, x: number, y: number): (number, number)
	local vx, vy = viewportSize(ctx)
	local chipW = 70
	local chipH = 36
	local maxX = math.max(8, vx - chipW - 8)
	local maxY = math.max(8, vy - chipH - 8)
	return math.clamp(x, 8, maxX), math.clamp(y, 8, maxY)
end

local function savedChipPosition(ctx: any): (number, number)
	local saved = getgenv().sigmaandskibidifights_restore_pos
	if type(saved) == "table" then
		local sx = tonumber(saved.X)
		local sy = tonumber(saved.Y)
		if sx and sy then
			return clampChipPosition(ctx, sx, sy)
		end
	end
	return clampChipPosition(ctx, 18, 148)
end

local function placeRestoreChip(ctx: any)
	local x, y = savedChipPosition(ctx)
	ctx.restoreChip.Position = UDim2.fromOffset(x, y)
	ctx.restoreChip.BackgroundTransparency = 0
	ctx.restoreLabel.TextTransparency = 0
	ctx.restoreStroke.Transparency = 0
	ctx.chipScale.Scale = 0.78
	ctx.restoreChip.Visible = true
end

local function openWindow(ctx: any)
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
	local token = ctx.transitionToken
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

local function closeWindow(ctx: any)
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
	local token = ctx.transitionToken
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

local function showNavPage(ctx: any, id: string)
	if ctx.destroyed or ctx.currentPage == id or not ctx.pages[id] then
		return
	end
	local previous = ctx.currentPage
	local first = previous == nil
	local fromRight = true
	if previous ~= nil then
		fromRight = (PAGE_ORDER[id] or 1) > (PAGE_ORDER[previous] or 0)
	end
	ctx.currentPage = id
	for pageId, page in pairs(ctx.pages) do
		local activeTween = ctx.pageTweens[pageId]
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
				local tw = TweenService:Create(page, TWEEN_PAGE, { Position = UDim2.fromOffset(0, 0) })
				ctx.pageTweens[pageId] = tw
				tw:Play()
			end
		else
			page.Visible = false
			page.Position = UDim2.fromOffset(0, 0)
		end
	end
	local indicatorY = (PAGE_Y[id] or 42) + 10
	if first then
		ctx.navIndicator.Position = UDim2.fromOffset(8, indicatorY)
	else
		TweenService:Create(ctx.navIndicator, TWEEN_NAV, { Position = UDim2.fromOffset(8, indicatorY) }):Play()
	end
	for navId, nav in pairs(ctx.navs) do
		nav.setActive(navId == id)
	end
	if ctx.refreshAll then
		ctx.refreshAll()
	end
end

local function refreshAll(ctx: any)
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

local function destroyGui(ctx: any)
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
		local connection = ctx.connections[index]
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
end
function Gui.build(api: any): any
	if not PlayerGui then
		error("SigmaAndSkibidi Fights GUI requires PlayerGui")
	end
	local oldGui = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsGui")
	if oldGui then
		oldGui:Destroy()
	end
	local oldHud = PlayerGui:FindFirstChild("SigmaAndSkibidiFightsHud")
	if oldHud then
		oldHud:Destroy()
	end

	local ctx: any = {
		api = api,
		config = (api and api.config) or CONFIG,
		defaults = SSF.Defaults,
		options = { hud = false },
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
		refreshErrorCount = 0,
	}

	local gui: any = {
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

	local screenGui = new("ScreenGui", {
		Name = "SigmaAndSkibidiFightsGui",
		DisplayOrder = 50,
		IgnoreGuiInset = true,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, PlayerGui)
	ctx.screenGui = screenGui

	local shade = new("Frame", {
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

	local window = new("Frame", {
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
	local windowScale = new("UIScale", { Scale = 1 }, window)
	ctx.windowScale = windowScale

	local titleBar = new("Frame", {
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
	local accentUnderline = new("Frame", {
		Name = "AccentUnderline",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 51),
		Size = UDim2.fromOffset(340, 1),
		ZIndex = 6,
	}, titleBar)
	paintGradient(accentUnderline, PAL.AccentHover, PAL.AccentDeep, 0)
	local titleSweep = new("Frame", {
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

	local emblem = new("Frame", {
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
	local dragBar = makeButton({
		Parent = titleBar,
		Name = "DragBar",
		Position = UDim2.fromOffset(252, 0),
		Size = UDim2.fromOffset(300, 52),
		Text = "",
		ZIndex = 8,
	})
	ctx.dragBar = dragBar

	local pingChip = new("Frame", {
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
	local pingDot = new("Frame", {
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
	local pingChipLabel = makeLabel({ Parent = pingChip, Position = UDim2.fromOffset(48, 3), Size = UDim2.fromOffset(38, 20), Font = FONT_HEAD, Text = "-- ms", TextColor3 = PAL.Dim, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 11 })
	ctx.pingDot = pingDot
	ctx.pingChipLabel = pingChipLabel

	local keyChip = new("Frame", {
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
	local keyBadge = new("Frame", {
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
	local topKeyLabel = makeLabel({ Parent = keyBadge, Position = UDim2.fromOffset(0, 0), Size = UDim2.fromScale(1, 1), Font = FONT_HEAD, Text = "E", TextColor3 = PAL.AccentSoft, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center, ZIndex = 12 })
	ctx.topKeyLabel = topKeyLabel

	local hideButton = makeButton({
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
	local hideStroke = stroke(hideButton, PAL.Stroke, 1)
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

	local sidebar = new("Frame", {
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
	local navIndicator = new("Frame", {
		Name = "NavIndicator",
		Active = false,
		BackgroundColor3 = PAL.White,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 52),
		Size = UDim2.fromOffset(3, 26),
		ZIndex = 6,
	}, sidebar)
	rounded(navIndicator, 2)
	paintGradient(navIndicator, PAL.AccentHover, PAL.AccentDeep, 90)
	ctx.navIndicator = navIndicator

	local navDefs = {
		{ id = "home", index = "01", label = "HOME", sub = "OVERVIEW", icon = "HM" },
		{ id = "main", index = "02", label = "MAIN", sub = "AUTO FIGHT", icon = "MN" },
		{ id = "block", index = "03", label = "BLOCK", sub = "DEFENSE", icon = "BL" },
		{ id = "brain", index = "04", label = "BRAIN", sub = "LEARNING", icon = "BR" },
		{ id = "settings", index = "05", label = "SETTINGS", sub = "INPUTS", icon = "ST" },
	}
	for index, def in ipairs(navDefs) do
		local navY = 42 + (index - 1) * 50
		ctx.navs[def.id] = makeNav(ctx, sidebar, def, navY)
	end

	local statusCard = makePanel(ctx, sidebar, 14, 304, 204, 128, { radius = 8 })
	local sideRing = new("Frame", {
		Name = "StatusRing",
		Active = false,
		BackgroundColor3 = PAL.Dim,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 12),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 6,
	}, statusCard)
	rounded(sideRing, 6)
	local sideDot = new("Frame", {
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

	makeLabel({
		Parent = sidebar,
		Position = UDim2.fromOffset(14, 448),
		Size = UDim2.fromOffset(204, 26),
		Font = FONT_BOLD,
		Text = "AUTO BLOCK: AYER (@ARISTOOEY)",
		TextColor3 = PAL.Dim,
		TextSize = 8,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Top,
		ZIndex = 6,
	})
	makeLabel({ Parent = sidebar, Position = UDim2.fromOffset(14, 512), Size = UDim2.fromOffset(204, 14), Font = FONT_BOLD, Text = "v" .. SSF.Version .. " - TSB AUTO FIGHT", TextColor3 = PAL.Dim, TextSize = 8, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 6 })

	local content = new("Frame", {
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
	local ambient = new("Frame", {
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

	local restoreChip = makeButton({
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
	local restoreStroke = stroke(restoreChip, PAL.AccentDeep, 1)
	local restoreLabel = makeLabel({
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
	local chipScale = new("UIScale", { Scale = 1 }, restoreChip)
	ctx.restoreChip = restoreChip
	ctx.restoreStroke = restoreStroke
	ctx.restoreLabel = restoreLabel
	ctx.chipScale = chipScale

	local toast = makeLabel({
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
	buildSettings(ctx, makePage(ctx, "settings"))

	addRefresher(ctx, function()
		local config = ctx.config
		local ms = pingMilliseconds()
		local pText = pingText(ms)
		local pColor = pingColor(ms)
		ctx.pingChipLabel.Text = pText
		ctx.pingChipLabel.TextColor3 = pColor
		ctx.pingDot.BackgroundColor3 = pColor
		ctx.sidePingLabel.Text = pText
		ctx.sidePingLabel.TextColor3 = pColor
		ctx.topKeyLabel.Text = keyLabel(config.Keys.Toggle)
		ctx.sideKeyLabel.Text = keyLabel(config.Keys.Toggle)

		local fightOn = config.Fights.Enabled == true
		local blockOn = config.AutoBlock.Enabled == true
		local trainingOn = config.Brain.Training == true
		local status = "STANDBY"
		local color = PAL.Dim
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

	local windowDragging = false
	local dragStartMouse = Vector2.zero
	local dragStartCenter = Vector2.zero
	local chipDragging = false
	local chipMoved = false
	local chipStartMouse = Vector2.zero
	local chipStartPos = Vector2.zero

	track(ctx, dragBar.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			windowDragging = true
			dragStartMouse = inputObject.Position
			local absPos = ctx.window.AbsolutePosition
			local absSize = ctx.window.AbsoluteSize
			local basePos = ctx.screenGui.AbsolutePosition
			dragStartCenter = Vector2.new(absPos.X - basePos.X + absSize.X / 2, absPos.Y - basePos.Y + absSize.Y / 2)
		end
	end)

	track(ctx, restoreChip.InputBegan, function(inputObject: any)
		if inputObject.UserInputType == Enum.UserInputType.MouseButton1 or inputObject.UserInputType == Enum.UserInputType.Touch then
			chipDragging = true
			chipMoved = false
			chipStartMouse = inputObject.Position
			local absPos = restoreChip.AbsolutePosition
			local basePos = screenGui.AbsolutePosition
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
		local isMove = inputObject.UserInputType == Enum.UserInputType.MouseMovement or inputObject.UserInputType == Enum.UserInputType.Touch
		if not isMove then
			return
		end
		local delta = inputObject.Position - dragStartMouse
		if windowDragging then
			local vx, vy = viewportSize(ctx)
			local absSize = ctx.window.AbsoluteSize
			local ww = absSize.X > 0 and absSize.X or (920 * ctx.fitScale)
			local wh = absSize.Y > 0 and absSize.Y or (600 * ctx.fitScale)
			local minX = ww / 2 + 8
			local maxX = math.max(minX, vx - ww / 2 - 8)
			local minY = wh / 2 + 8
			local maxY = math.max(minY, vy - wh / 2 - 8)
			local cx = math.clamp(dragStartCenter.X + delta.X, minX, maxX)
			local cy = math.clamp(dragStartCenter.Y + delta.Y, minY, maxY)
			ctx.window.Position = UDim2.fromOffset(cx, cy)
		end
		if chipDragging then
			local chipDelta = inputObject.Position - chipStartMouse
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
				local pos = ctx.restoreChip.Position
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
			local pos = ctx.restoreChip.Position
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
		local now = os.clock()
		if ctx.toastLabel and ctx.toastLabel.Visible and now >= (ctx.toastExpires or 0) then
			ctx.toastLabel.Visible = false
		end
		if ctx.gui and ctx.gui.visible and not ctx.closing then
			for index = 1, #ctx.sheens do
				local sheenGradient = ctx.sheens[index]
				if sheenGradient then
					local phase = (now * 0.115 + index * 0.173) % 1
					sheenGradient.Offset = Vector2.new(-0.9 + phase * 1.8, 0)
				end
			end
			if ctx.titleSweep then
				local cycle = now % 5.2
				local p = math.min(1, cycle / 3.4)
				local eased = p * p * (3 - 2 * p)
				ctx.titleSweep.Position = UDim2.fromOffset(-180 + eased * 1100, 51)
			end
			if ctx.sideRing then
				local pulse = 0.5 + 0.5 * math.sin(now * 2.6)
				ctx.sideRing.BackgroundTransparency = 0.35 + pulse * 0.5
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
local active = true
local hotkeyConnection = nil

local previousUnload = getgenv().sigmaandskibidifights_unload
if type(previousUnload) == "function" then
	pcall(previousUnload)
end
local legacyBlock = getgenv().M1AutoBlock
if type(legacyBlock) == "table" and type(legacyBlock.stop) == "function" then
	pcall(legacyBlock.stop)
end
for _, guiName in ipairs({"SigmaAndSkibidiFightsGui", "SigmaAndSkibidiGui", "SigmaAndShibiGui", "SkibidiAndSigmaGui"}) do
	local stale = PlayerGui:FindFirstChild(guiName)
	if stale then
		stale:Destroy()
	end
end

local humanize = SSF.Humanize
local world = SSF.World
local input = SSF.Input
local recorder = SSF.Recorder
local autoBlock = SSF.AutoBlock
local brain = SSF.Brain
local guiModule = SSF.Gui

local keyByName = {}
for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
	keyByName[item.Name] = item
end

local function keyFor(bindingName: any)
	local value = CONFIG.Keys[bindingName]
	if type(value) == "string" then
		return keyByName[value] or keyByName[value:upper()] or keyByName[value:lower()]
	end
	return nil
end

local api = {
	version = SSF.Version,
	name = SSF.Name,
	config = CONFIG,
	humanize = humanize,
	world = world,
	input = input,
	recorder = recorder,
	autoblock = autoBlock,
	brain = brain,
	enabled = false,
	gui = nil,
}

local function refreshGui()
	if api.gui and type(api.gui.refresh) == "function" then
		pcall(api.gui.refresh)
	end
end

local function setEnabled(enabled: any)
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

local function setAutoBlock(enabled: any)
	enabled = enabled == true
	CONFIG.AutoBlock.Enabled = enabled
	if autoBlock and type(autoBlock.setEnabled) == "function" then
		pcall(autoBlock.setEnabled, enabled)
	end
	refreshGui()
	return enabled
end

local function setTraining(enabled: any)
	enabled = enabled == true
	if brain and type(brain.setTraining) == "function" then
		pcall(brain.setTraining, enabled)
	end
	refreshGui()
	return enabled
end

local function setRecorder(enabled: any)
	enabled = enabled == true
	if recorder and type(recorder.setEnabled) == "function" then
		pcall(recorder.setEnabled, enabled)
	elseif CONFIG.Recorder ~= nil then
		CONFIG.Recorder.Enabled = enabled
	end
	refreshGui()
	return enabled
end

local function clearRecording()
	if recorder and type(recorder.clear) == "function" then
		local ok, cleared = pcall(recorder.clear)
		refreshGui()
		return ok and cleared == true
	end
	refreshGui()
	return false
end

local function setTargetMode(mode: any, key: any, label: any)
	local targetMode = mode == "Target" and "Target" or "Auto"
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

local function saveBrain()
	if brain and type(brain.save) == "function" then
		local ok, saved = pcall(brain.save)
		return ok and saved == true
	end
	return false
end

local function resetBrain()
	if brain and type(brain.resetLearning) == "function" then
		pcall(brain.resetLearning)
	end
	refreshGui()
	return true
end

local function unload()
	if not active then
		return true
	end
	active = false
	if hotkeyConnection then
		hotkeyConnection:Disconnect()
		hotkeyConnection = nil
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
api.setAutoTarget = function()
	return setTargetMode("Auto")
end
api.saveBrain = saveBrain
api.resetBrain = resetBrain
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
if brain and type(brain.setEnabled) == "function" then
	pcall(brain.setEnabled, false)
end
if autoBlock and type(autoBlock.setEnabled) == "function" then
	pcall(autoBlock.setEnabled, false)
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
	local pressed = inputObject.KeyCode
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
