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
local CACHE_LIFETIME = 0.016

local rosterCache = nil
local rosterCacheAt = -1
local ROSTER_LIFETIME = 0.05
local dummyCache = nil
local dummyCacheAt = -1
local DUMMY_LIFETIME = 0.15
local MAX_SCAN_VISITS = 6000
local MAX_SCAN_DEPTH = 8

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
	local display = player.DisplayName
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
	local fullName = character:GetFullName()
	fullName = string.gsub(fullName, "^Workspace%.", "")
	return "dummy:" .. fullName
end

local characterKey: any

characterKey = function(character: any)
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

local sameTeam: any

sameTeam = function(character: any)
	local mine = LocalPlayer.Team
	local player = Players:GetPlayerFromCharacter(character)
	if mine and player and player.Team and player.Team == mine then
		return true
	end
	return false
end

local scanNonPlayerCharacters: any

scanNonPlayerCharacters = function(): { any }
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

local collectEnemyCharacters: any

collectEnemyCharacters = function(): { any }
	local list: { any } = {}
	local seen = {}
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

local describe: any

describe = function(character: any, mineRoot: any, now: any)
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
	local dashAtt = character:GetAttribute("JustForwardDashed")
	local dashFlag = dashAtt == true or (type(dashAtt) == "number" and dashAtt ~= 0)
	local dashing = dashFlag or velocity.Magnitude >= 42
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

local deadEntry: any

deadEntry = function(key: any, kind: any, label: any, character: any, mineRoot: any)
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
	local addPlayerEntry: any
	addPlayerEntry = function(player: any)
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

function World.rotateCameraToward(camera: any, targetPosition: any, maxTurn: any, origin: any)
	if camera == nil then
		return
	end
	local cframe = camera.CFrame
	local position = cframe.Position
	local yawFrom = origin ~= nil and origin or position
	local wanted = World.yawTo(yawFrom, targetPosition)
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
		local ok, result = pcall(humanoid.GetState, humanoid)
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
