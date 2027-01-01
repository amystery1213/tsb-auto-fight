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
