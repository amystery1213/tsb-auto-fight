-- World perception
local World = {}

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
local cached = nil
local cachedAt = -1
local CACHE_LIFETIME = 0.04

local function rootOf(character)
	if not character then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function humanoidOf(character)
	if not character then
		return nil
	end
	return character:FindFirstChildOfClass("Humanoid")
end

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

function World.isStunned(character)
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

function World.isBlocking(character)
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

function World.charStyle(character)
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

local function sameTeam(character)
	local mine = LocalPlayer.Team
	local player = Players:GetPlayerFromCharacter(character)
	if mine and player and player.Team and player.Team == mine then
		return true
	end
	return false
end

local function addCandidate(list, seen, character)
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

local function collectEnemyCharacters()
	local list = {}
	local seen = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			addCandidate(list, seen, player.Character)
		end
	end
	local live = World.live or Workspace:FindFirstChild("Live")
	if live then
		for _, child in ipairs(live:GetChildren()) do
			if child:IsA("Model") then
				addCandidate(list, seen, child)
			elseif child:IsA("Folder") then
				for _, nested in ipairs(child:GetChildren()) do
					if nested:IsA("Model") then
						addCandidate(list, seen, nested)
					end
				end
			end
		end
		World.live = live
	end
	return list
end

local function describe(character, mineRoot, now)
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
	return {
		character = character,
		root = root,
		humanoid = humanoid,
		name = character.Name,
		style = style,
		distance = (position - ((mineRoot and mineRoot.Position) or position)).Magnitude,
		flatDistance = flatDistance,
		health = health,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and health / maxHealth or 0,
		stunned = World.isStunned(character),
		blocking = World.isBlocking(character),
		dashing = dashing,
		velocity = velocity,
		position = position,
		lastDamageAt = lastDamageAt,
	}
end

function World.enemies(refresh)
	local now = os.clock()
	if not refresh and cached and now - cachedAt < CACHE_LIFETIME then
		return cached
	end
	local mine = LocalPlayer.Character
	local mineRoot = rootOf(mine)
	local list = {}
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

function World.bestTarget(preferStunned)
	local list = World.enemies()
	if #list == 0 then
		return nil
	end
	local best = nil
	local bestScore = math.huge
	for _, info in ipairs(list) do
		local score = info.flatDistance
		if info.stunned then
			score -= preferStunned and 10 or 3
		end
		if info.blocking then
			score += 2
		end
		if info.character == LocalPlayer.Character then
			score += 1000
		end
		if score < bestScore then
			bestScore = score
			best = info
		end
	end
	return best
end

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
		velocity = root and flat(root.AssemblyLinearVelocity) or Vector3.zero,
	}
end

function World.clear()
	table.clear(lastHealth)
	table.clear(lastSeen)
	cached = nil
	cachedAt = -1
end

SSF.World = World
