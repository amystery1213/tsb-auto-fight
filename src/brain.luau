-- Brain: humanized fight intents, Strongest Hero move plans, contextual UCB1 learner
local Brain: any = {}

Brain.onUpdate = nil

local Humanizer = SSF.Humanize
local World = SSF.World
local Input = SSF.Input
local Recorder = SSF.Recorder

local FOLDER = "SigmaAndSkibidiFights"
local SAVE_PATH = FOLDER .. "/brain_v2.json"
local LEGACY_PATH = FOLDER .. "/brain_v1.json"
local UPDATE_INTERVAL = 0.52
local UNTRUSTED_BONUS = 0.05
local MAX_CONTEXTS = 256
local MAX_TRAIL = 8
local TAIL_WINDOW = 1.35
local STRIKE_RANGE = 5.6
local STRIKE_CLOSE = 4.7
local FWD_DASH_MIN = 14.0
local FWD_DASH_MAX = 26.5
local FWD_DASH_LEAD = 0.11
local STRIKE_GAP_MIN = 0.37
local STRIKE_GAP_MAX = 0.42
local STRIKE_RETRIES = 2
local STEP_IN_DIST = 3.35
local PLAN_LAUNCHES_PER_TICK = 3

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
	NormalPunch = Enum.KeyCode.One,
	ConsecutivePunches = Enum.KeyCode.Two,
	Shove = Enum.KeyCode.Three,
	Uppercut = Enum.KeyCode.Four,
}

local PLAN_CATEGORIES = {
	forward_dash = { "dashes" },
	side_catch = { "sideDashes", "dashes" },
	side_evade = { "sideDashes" },
	m1_chain_3 = { "combos" },
	m1_four = { "combos" },
	m1_3_normal = { "combos", "normalPunch" },
	m1_2_cp_m1_np = { "combos", "consecutivePunches", "normalPunch" },
	cp_uppercut_normal = { "combos", "consecutivePunches", "uppercut", "normalPunch" },
	uppercut_normal = { "combos", "uppercut", "normalPunch" },
	m1_3_shove = { "combos", "shove" },
	m1_3_cp = { "combos", "consecutivePunches" },
	downslam_cp = { "combos", "consecutivePunches" },
	uppercut_catch_shove = { "combos", "uppercut", "shove" },
	shove_poke = { "shove" },
	normal_punch_poke = { "normalPunch" },
	consecutive_punches = { "consecutivePunches" },
}

local UTILITY_PLANS = {
	guard_approach = true,
	approach = true,
	strafe_guard = true,
	retreat_guard = true,
	bait_guard = true,
}

local DEFAULT_SKILL_CD = {
	NormalPunch = 20.0,
	ConsecutivePunches = 15.0,
	Shove = 10.0,
	Uppercut = 20.0,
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

local flat: any

flat = function(vector: any)
	return Vector3.new(vector.X, 0, vector.Z)
end

local wrapAngle: any

wrapAngle = function(angle: any)
	return (angle + math.pi) % (math.pi * 2) - math.pi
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
	local brainCfg = CONFIG.Brain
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

local distBucket: any

distBucket = function(d: any)
	if d <= 5.5 then
		return "P"
	elseif d <= 9.5 then
		return "C"
	elseif d <= 18 then
		return "M"
	end
	return "F"
end

local hpBucket: any

hpBucket = function(ratio: any)
	if ratio < 0.35 then
		return "L"
	elseif ratio < 0.7 then
		return "M"
	end
	return "H"
end

local hpRatioOf: any

hpRatioOf = function(info: any)
	local ratio = tonumber(info.hpRatio)
	if ratio == nil then
		local hp = tonumber(info.health) or 0
		local mx = tonumber(info.maxHealth) or 0
		ratio = mx > 0 and (hp / mx) or 0
	end
	return math.clamp(ratio, 0, 1)
end

local targetDistance: any

targetDistance = function(e: any)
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
	if guardDesired then
		Input.keyDown(FKEY, 0.4)
		guardApplied = true
	elseif guardApplied then
		Input.keyUp(FKEY)
		guardApplied = false
	end
end

local clearIntent: any

clearIntent = function(hardStop: any)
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

local camBasis: any

camBasis = function()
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

local keysToward: any

keysToward = function(worldDir: any, camLook: any, camRight: any)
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

local bandit = { contexts = {} }
local stats = defaultStats()
local state = { started = false, training = false, gen = 0 }
local rt: any = {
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
	nextM1At = 0,
	ult = {},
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

local resetUlt: any
local resetSession: any

resetSession = function()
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
	rt.nextM1At = 0
	if resetUlt ~= nil then
		resetUlt()
	end
end

-- ---------------------------------------------------------------------------
-- Aim controller: human reaction lag, dead zone, capped turn rate, glances
-- ---------------------------------------------------------------------------
local HUMAN_AIM = {
	reactMin = 0.004,
	reactMax = 0.012,
	rootDead = 0.012,
	rootFocusDead = 0.003,
	rootRate = 24.0,
	rootFocusRate = 38.0,
	camDead = 0.012,
	camRate = 18.0,
	glanceChance = 0,
	accel = 60,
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
local currentMoveset: any
currentMoveset = function()
	local cfg = CONFIG.Fights and CONFIG.Fights.Moveset
	if type(cfg) == "string" and cfg ~= "" and cfg ~= "Auto" then
		return cfg
	end
	local ch = LocalPlayer.Character
	local style = ch and World.charStyle(ch) or "Unknown"
	local low = string.lower(tostring(style))
	if string.find(low, "bald", 1, true) or string.find(low, "saitama", 1, true) or string.find(low, "strongest", 1, true) or string.find(low, "ultimate", 1, true) then
		return "StrongestHero"
	end
	return "StrongestHero"
end

local skillCooldownOf: any

skillCooldownOf = function(name: any)
	local tableCfg = CONFIG.Fights and CONFIG.Fights.SkillCooldowns
	local value = type(tableCfg) == "table" and tonumber(tableCfg[name]) or nil
	return math.clamp(value or DEFAULT_SKILL_CD[name] or 15, 0.5, 90)
end

local dashCooldownOf: any

dashCooldownOf = function(slot: any)
	local f = CONFIG.Fights
	if slot == "Side" then
		return math.clamp(tonumber(f and f.SideDashCooldown) or DEFAULT_SIDE_CD, 0.2, 30)
	end
	return math.clamp(tonumber(f and f.ForwardDashCooldown) or DEFAULT_FWD_CD, 0.5, 30)
end

local markSkillUsed: any

markSkillUsed = function(name: any)
	local now = nowFn()
	rt.skillReadyAt[name] = now + skillCooldownOf(name)
end

local markDashUsed: any

markDashUsed = function(slot: any)
	local now = nowFn()
	rt.dashReadyAt[slot] = now + dashCooldownOf(slot)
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

local sampleEnemy: any

sampleEnemy = function()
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
	local stateOk, stateValue = pcall(hum.GetState, hum)
	if stateOk then
		stateName = stateValue
	end
	local airborne = stateName == Enum.HumanoidStateType.Jumping or stateName == Enum.HumanoidStateType.Freefall
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local dashAtt = ch:GetAttribute("JustForwardDashed")
	local dashFlag = dashAtt == true or (type(dashAtt) == "number" and dashAtt ~= 0)
	local dashing = dashFlag or flatVel.Magnitude >= 42
	return {
		character = ch,
		root = root,
		position = pos,
		flatDist = dist,
		dir = dir,
		velocity = flatVel,
		vertical = vel.Y,
		look = look,
		health = hum.Health,
		maxHealth = maxHealth,
		hpRatio = maxHealth > 0 and hum.Health / maxHealth or 0,
		airborne = airborne or (pos.Y - myPos.Y > 2.5),
		stunned = World.isStunned(ch),
		blocked = World.isBlocking(ch),
		dashing = dashing,
	}
end

local sampleMe: any

sampleMe = function()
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
	local stateOk, stateValue = pcall(hum.GetState, hum)
	if stateOk then
		stateName = stateValue
	end
	local airborne = stateName == Enum.HumanoidStateType.Jumping or stateName == Enum.HumanoidStateType.Freefall
	local rootVel = root.AssemblyLinearVelocity or Vector3.zero
	return {
		character = ch,
		root = root,
		humanoid = hum,
		position = root.Position,
		velocity = Vector3.new(rootVel.X, 0, rootVel.Z),
		dir = flat(root.CFrame.LookVector),
		stunned = World.isStunned(ch),
		airborne = airborne,
	}
end

local dirFlat: any

dirFlat = function(fromPos: any, toPos: any)
	local d = flat(toPos - fromPos)
	if d.Magnitude < 0.01 then
		return Vector3.zero
	end
	return d.Unit
end

local ULT_G = Enum.KeyCode.G
local ULT_R = Enum.KeyCode.R
local ULT_ONE = Enum.KeyCode.One
local ULT_TWO = Enum.KeyCode.Two
local ULT_THREE = Enum.KeyCode.Three
local ULT_KEYS = { "Death Counter", "Table Flip", "Serious Punch", "Omni Directional Punch" }
local ultStats = {
	casts = 0,
	punches = 0,
	flips = 0,
	counters = 0,
	spares = 0,
	finishes = 0,
	outcome = "none",
}

local newUltRuntime: any
newUltRuntime = function(): any
	return { strong = {}, active = false, engaged = false, mode = "", phase = "idle", planDone = false }
end

resetUlt = function()
	rt.ult = newUltRuntime()
end

rt.ult = newUltRuntime()

local ultConfigParts: any
ultConfigParts = function()
	local f = CONFIG.Fights
	if f == nil then
		return false, "Auto", 0.4, 15
	end
	local mode = f.UltimateMode
	if mode ~= "Recover" and mode ~= "Counter" then
		mode = "Auto"
	end
	local threshold = math.clamp(tonumber(f.UltimateHealth) or 0.4, 0.1, 0.85)
	local farMin = math.clamp(tonumber(f.UltimateFarMin) or 15, 6, 30)
	return f.UseUltimate == true, mode, threshold, farMin
end

local ultScan: any
ultScan = function()
	local strong = {}
	local count = 0
	local attr = false
	local add: any = function(raw: any)
		if type(raw) ~= "string" then
			return
		end
		for i = 1, #ULT_KEYS do
			local name = ULT_KEYS[i]
			if strong[name] ~= true and string.find(raw, name, 1, true) then
				strong[name] = true
				count += 1
				return
			end
		end
	end
	pcall(function()
		local sources = { LocalPlayer:FindFirstChild("Backpack"), LocalPlayer.Character }
		for s = 1, 2 do
			local src = sources[s]
			if src ~= nil then
				local kids = src:GetChildren()
				for i = 1, math.min(#kids, 64) do
					local kid = kids[i]
					if kid:IsA("Tool") then
						add(kid.Name)
					end
				end
			end
		end
		local targets = { LocalPlayer, LocalPlayer.Character }
		for s = 1, 2 do
			local obj = targets[s]
			if obj ~= nil then
				local attrs = obj:GetAttributes()
				local seen = 0
				for key, val in pairs(attrs) do
					seen += 1
					if seen > 80 then
						break
					end
					if val == true then
						local low = string.lower(tostring(key))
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
	local u = rt.ult
	if u == nil then
		return false
	end
	if now - (tonumber(u.scanAt) or 0) < 0.035 then
		return u.active == true
	end
	u.scanAt = now
	local scan = ultScan()
	local active = scan.count > 0 or scan.attr == true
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
		u.planDone = false
	elseif u.active and not active then
		u.active = false
		u.planDone = false
		u.lockAim = false
		u.buildBias = false
	end
	return active
end

local ultUnit: any
ultUnit = function(ch: any)
	if ch == nil or ch.Parent == nil then
		return nil
	end
	local hum = findHumanoid(ch)
	local root = findRoot(ch)
	if hum == nil or root == nil or (tonumber(hum.Health) or 0) <= 0 then
		return nil
	end
	return { character = ch, humanoid = hum, root = root, position = root.Position }
end

local ultLiveMe: any
ultLiveMe = function()
	local ch = LocalPlayer.Character
	local unit = ultUnit(ch)
	if unit == nil then
		return nil
	end
	local hum = unit.humanoid
	local root = unit.root
	local health = tonumber(hum.Health) or 0
	local maxHealth = tonumber(hum.MaxHealth) or 100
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
	local list = {}
	if me == nil or type(rt.enemies) ~= "table" then
		return list
	end
	for i = 1, math.min(#rt.enemies, 48) do
		local e = rt.enemies[i]
		local unit = e ~= nil and e.alive ~= false and ultUnit(e.character) or nil
		if unit ~= nil then
			local pos = unit.position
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
	local best = nil
	for i = 1, #list do
		local e = list[i]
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
	local ch = LocalPlayer.Character
	if ch ~= nil then
		pcall(World.rotateRootToward, ch, point, nil)
	end
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		pcall(World.rotateCameraToward, camera, point, nil)
	end
end

local ultHasSkill: any
ultHasSkill = function(name: any)
	local u = rt.ult
	return u.strong[name] == true or ((tonumber(u.strongCount) or 0) == 0 and u.attr == true)
end

local ultSetPhase: any
ultSetPhase = function(phase: any)
	rt.ult.phase = phase
end

local learnedTiming: any

learnedTiming = function(name: any, minValue: any, maxValue: any)
	if CONFIG.Brain == nil then
		return nil
	end
	local learnOn = CONFIG.Brain.LearnFromMe == true or (CONFIG.Recorder ~= nil and CONFIG.Recorder.Enabled == true)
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
	local value = tonumber(timing[name])
	if value == nil or value ~= value then
		return nil
	end
	return math.clamp(value, minValue, maxValue)
end

local restoreAutoRotate: any

restoreAutoRotate = function()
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

local rotateToward: any

rotateToward = function(myChar: any, targetPos: any, maxTurn: any)
	if myChar == nil or targetPos == nil then
		return
	end
	pcall(World.rotateRootToward, myChar, targetPos, maxTurn or 6.0)
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		pcall(World.rotateCameraToward, camera, targetPos, maxTurn or 6.0)
	end
end

local enemyPressure: any

enemyPressure = function(en: any, now: any, range: any): boolean
	if en == nil then
		return false
	end
	local limit = tonumber(range) or 8.5
	local d = tonumber(en.flatDist) or 999
	if d > limit then
		return false
	end
	if en.dashing == true then
		return true
	end
	if now - (rt.lastSelfDamageAt or -99) <= 0.65 then
		return true
	end
	local me = sampleMe()
	if me == nil then
		return false
	end
	local toMe = flat(me.position - en.position)
	if toMe.Magnitude < 0.05 then
		return d <= 5.2
	end
	toMe = toMe.Unit
	local enemyVel = en.velocity or Vector3.zero
	if enemyVel:Dot(toMe) >= 15 then
		return true
	end
	if d <= 5.2 then
		local look = en.look
		if look ~= nil and look.Magnitude > 0.05 then
			return look.Unit:Dot(toMe) >= 0.15
		end
	end
	return false
end

local runApproach: any

runApproach = function(guardCapable: any, stopDist: any, timeout: any)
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
			local guardNow = guardCapable == true and enemyPressure(en, ex.now(), 6.0)
			ex.face(0.15)
			ex.align(true)
			ex.setWorldDir(en.dir, guardNow)
			ex.wait(hRange(0.012, 0.02))
		end
		ex.stopMove()
	end
end

local runStrafeGuard: any

runStrafeGuard = function(ex: any)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	local dir = en.dir
	local side = Vector3.new(-dir.Z, 0, dir.X) * (hChance(0.5) and 1 or -1)
	local untilAt = ex.now() + hRange(0.22, 0.36)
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
		local pressed = enemyPressure(en2, ex.now(), 6.5)
		if not pressed and en2.flatDist > 6.5 then
			break
		end
		local moveDir = side * 0.9 + en2.dir * 0.25
		if moveDir.Magnitude > 0.05 then
			moveDir = moveDir.Unit
		else
			moveDir = en2.dir
		end
		ex.setWorldDir(moveDir, pressed)
		ex.wait(hRange(0.012, 0.02))
	end
	ex.stopMove()
end

local runRetreatGuard: any

runRetreatGuard = function(ex: any)
	local untilAt = ex.now() + hRange(0.26, 0.44)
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
		if not enemyPressure(en, ex.now(), 8.5) then
			break
		end
		ex.setWorldDir(-en.dir, true)
		ex.wait(hRange(0.012, 0.02))
	end
	ex.stopMove()
end

local runBaitGuard: any

runBaitGuard = function(ex: any)
	local untilAt = ex.now() + hRange(0.34, 0.58)
	while ex.now() < untilAt do
		if ex.dead then
			return
		end
		local en = ex.enemy()
		if en == nil then
			break
		end
		if en.flatDist <= 4.0 or en.flatDist > 6.5 then
			break
		end
		if enemyPressure(en, ex.now(), 5.2) then
			ex.setWorldDir(-en.dir, true)
		else
			ex.stopMove()
		end
		ex.wait(hRange(0.012, 0.02))
	end
	ex.stopMove()
end

local runForwardDash: any

runForwardDash = function(ex: any)
	if ex.dead or not ex.canAct() then
		return
	end
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	if en.flatDist < FWD_DASH_MIN or en.flatDist > FWD_DASH_MAX then
		return
	end
	ex.stopMove()
	ex.face(0.24)
	ex.align(true)
	ex.wait(hRange(0.004, 0.008))
	if ex.dead or not ex.canAct() then
		return
	end
	en = ex.enemy()
	me = ex.me()
	if en == nil or me == nil then
		return
	end
	local dir = dirFlat(me.position, en.position + en.velocity * FWD_DASH_LEAD)
	if dir == Vector3.zero then
		dir = en.dir
	end
	if not ex.beginDash("Forward", dir) then
		ex.stopMove()
		return
	end
	en = ex.enemy()
	me = ex.me()
	if en == nil or me == nil then
		ex.stopMove()
		return
	end
	local dashAt = ex.now()
	local minDist = en.flatDist
	local passed = false
	while ex.now() - dashAt < 0.42 do
		if ex.dead then
			return
		end
		local e2 = ex.enemy()
		local m2 = ex.me()
		if e2 == nil or m2 == nil then
			break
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
		local d2 = flat(e2.position + e2.velocity * 0.05 - m2.position)
		if d2.Magnitude > 0.05 then
			ex.setWorldDir(d2.Unit, false)
		end
		ex.wait(hRange(0.008, 0.012))
	end
	ex.stopMove()
	ex.afterDashStrike()
end

local runSideCatch: any

runSideCatch = function(ex: any)
	if ex.dead or not ex.canAct() then
		return
	end
	if ex.sideDashToward(4.6, 0.26) then
		ex.afterDashStrike()
	end
end

local runSideEvade: any

runSideEvade = function(ex: any)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	ex.face(0.18)
	ex.align(true)
	ex.wait(hRange(0.003, 0.006))
	en = ex.enemy()
	me = ex.me()
	if en == nil or me == nil then
		return
	end
	local dir = dirFlat(me.position, en.position)
	if dir == Vector3.zero then
		dir = en.dir
	end
	local sideSign = hChance(0.5) and 1 or -1
	local side = Vector3.new(-dir.Z, 0, dir.X) * sideSign
	if not ex.beginDash("Side", side) then
		ex.stopMove()
		return
	end
	ex.wait(hRange(0.018, 0.03))
	ex.stopMove()
end

local runM1Chain3: any

runM1Chain3 = function(ex: any)
	ex.m1Chain(3, {})
end

local runM1Four: any

runM1Four = function(ex: any)
	ex.m1Chain(4, {})
end

local runM1ThreeNormal: any

runM1ThreeNormal = function(ex: any)
	if not ex.m1Chain(3, { fastLast = true }) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.5)
	ex.align(true)
	ex.skillStrike("NormalPunch", 0.5, { range = STRIKE_RANGE + 0.65, afterHit = hRange(0.04, 0.08) })
end

local runM1TwoCpM1Normal: any

runM1TwoCpM1Normal = function(ex: any)
	if not ex.m1Chain(2, { fastLast = true }) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.48)
	ex.align(true)
	if not ex.skillStrike("ConsecutivePunches", 0.36, { range = STRIKE_RANGE + 0.55 }) then
		return
	end
	local waitCp = learnedTiming("cpToM1", 0.25, 1.5) or hRange(0.56, 0.70)
	ex.wait(waitCp)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.12, false)
	ex.face(0.48)
	ex.align(true)
	if not ex.strike({ range = STRIKE_RANGE + 0.55, retries = 1 }) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.5)
	ex.align(true)
	ex.skillStrike("NormalPunch", 0.5, { range = STRIKE_RANGE + 0.65, afterHit = hRange(0.04, 0.08) })
end

local runCpUppercutNormal: any

runCpUppercutNormal = function(ex: any)
	if not ex.skillStrike("ConsecutivePunches", 0.36, { range = STRIKE_RANGE + 0.55 }) then
		return
	end
	local waitCp = learnedTiming("cpToUpper", 0.25, 1.5) or hRange(0.56, 0.70)
	ex.wait(waitCp)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.12, false)
	ex.face(0.5)
	ex.align(true)
	if not ex.uppercutStrike() then
		return
	end
	local waitUpper = learnedTiming("upperNormal", 0.06, 0.32) or hRange(0.075, 0.13)
	ex.wait(waitUpper)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.5)
	ex.align(true)
	ex.skillStrike("NormalPunch", 0.5, { range = STRIKE_RANGE + 0.7, afterHit = hRange(0.04, 0.08) })
end

local runUppercutNormal: any

runUppercutNormal = function(ex: any)
	if not ex.uppercutStrike() then
		return
	end
	local waitUpper = learnedTiming("upperNormal", 0.06, 0.32) or hRange(0.075, 0.13)
	ex.wait(waitUpper)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.5)
	ex.align(true)
	ex.skillStrike("NormalPunch", 0.5, { range = STRIKE_RANGE + 0.7, afterHit = hRange(0.04, 0.08) })
end

local runM1ThreeShove: any

runM1ThreeShove = function(ex: any)
	if not ex.m1Chain(3, { fastLast = true }) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	if not ex.skillStrike("Shove", 0.3, { range = STRIKE_RANGE + 0.55, afterHit = hRange(0.025, 0.045) }) then
		return
	end
	local waitShove = learnedTiming("shoveToM1", 0.06, 0.4) or hRange(0.09, 0.15)
	ex.wait(waitShove)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.48)
	ex.align(true)
	ex.strike({ range = STRIKE_RANGE + 0.55, retries = 1 })
end

local runM1ThreeCp: any

runM1ThreeCp = function(ex: any)
	if not ex.m1Chain(3, { fastLast = true }) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	if ex.skillStrike("ConsecutivePunches", 0.36, { range = STRIKE_RANGE + 0.55 }) then
		ex.wait(hRange(0.34, 0.46))
	end
end

local runDownslamCp: any

runDownslamCp = function(ex: any)
	if not ex.downslamStrike() then
		return
	end
	local waitCp = learnedTiming("downslamCp", 0.04, 0.24) or hRange(0.06, 0.10)
	ex.wait(waitCp)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.5)
	ex.align(true)
	ex.skillStrike("ConsecutivePunches", 0.38, { range = STRIKE_RANGE + 0.7 })
end

local runUppercutCatchShove: any

runUppercutCatchShove = function(ex: any)
	if not ex.uppercutStrike() then
		return
	end
	local waitCatch = learnedTiming("upperCatch", 0.06, 0.4) or hRange(0.13, 0.20)
	ex.wait(waitCatch)
	if ex.dead or not ex.canAct() then
		return
	end
	if not ex.sideDashToward(4.6, 0.26) then
		return
	end
	if ex.dead or not ex.canAct() then
		return
	end
	ex.face(0.5)
	ex.align(true)
	ex.skillStrike("Shove", 0.3, { range = STRIKE_RANGE + 0.65, afterHit = hRange(0.03, 0.05) })
end

local runShovePoke: any

runShovePoke = function(ex: any)
	if not ex.skillStrike("Shove", 0.3, { range = STRIKE_RANGE + 0.55, afterHit = hRange(0.03, 0.05) }) then
		return
	end
	local waitShove = learnedTiming("shoveToM1", 0.06, 0.4) or hRange(0.09, 0.15)
	ex.wait(waitShove)
	if ex.dead or not ex.canAct() then
		return
	end
	ex.closeTo(5.1, 0.1, false)
	ex.face(0.48)
	ex.align(true)
	ex.strike({ range = STRIKE_RANGE + 0.55, retries = 1 })
end

local runNormalPunchPoke: any

runNormalPunchPoke = function(ex: any)
	ex.skillStrike("NormalPunch", 0.5, { range = STRIKE_RANGE + 0.7, afterHit = hRange(0.05, 0.09) })
end

local runConsecutivePunches: any

runConsecutivePunches = function(ex: any)
	if ex.skillStrike("ConsecutivePunches", 0.36, { range = STRIKE_RANGE + 0.55 }) then
		ex.wait(hRange(0.34, 0.46))
	end
end

local runUltRecover: any
runUltRecover = function(ex: any)
	local u = rt.ult
	u.lockAim = true
	u.buildBias = false
	ex.stopMove()
	if (u.castCount or 0) == 0 then
		local me = ultLiveMe()
		local list = me ~= nil and ultEnemyList(me) or {}
		if ex.dead or not rt.ult.active or me == nil or #list == 0 then
			ultSetPhase("wait_enemy")
			return
		end
		local _, _, _, farMin = ultConfigParts()
		ultSetPhase("retreat")
		local untilAt = ex.now() + 1.85
		while ex.now() < untilAt and not ex.dead and rt.ult.active do
			local near = ultPick(list, false)
			if near == nil or near.flatDistance >= farMin + 1 then
				break
			end
			local dir = flat(me.position - near.position)
			ex.setWorldDir(dir.Magnitude > 0.05 and dir.Unit or Vector3.new(1, 0, 0), false)
			ex.wait(0.03)
			me = ultLiveMe()
			if me == nil then
				break
			end
			list = ultEnemyList(me)
		end
		ex.stopMove()
		if ex.dead or not rt.ult.active or me == nil then
			return
		end
		local far = ultPick(list, true)
		local punch = ultHasSkill("Serious Punch")
		local choice = nil
		local aim = nil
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
			ultSetPhase("no_skill")
			return
		end
		local lead = aim.root.AssemblyLinearVelocity or Vector3.zero
		local point = aim.position + flat(lead) * (choice == "punch" and 0.16 or 0.05)
		ultSnapAim(point)
		ex.stopMove()
		ex.wait(hRange(0.015, 0.03))
		if ex.dead or not rt.ult.active then
			return
		end
		local key = choice == "punch" and ULT_THREE or ULT_TWO
		local skill = choice == "punch" and "Serious Punch" or "Table Flip"
		u.castCount = 1
		u.castSkill = skill
		u.castAt = ex.now()
		ultSetPhase("cast")
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		Input.tapKey(key, hHold(0.05, 0.085))
		if choice == "punch" then
			ultStats.punches += 1
			ultStats.outcome = "serious-punch"
		else
			ultStats.flips += 1
			ultStats.outcome = "table-flip"
		end
		ex.wait(0.38)
		if rt.ult.active and ultHasSkill(skill) then
			u.castCount = 2
			Input.tapKey(key, hHold(0.05, 0.085))
		end
	end
	ultSetPhase("cast_wait")
	local rideUntil = (tonumber(u.castAt) or ex.now()) + 10.6
	while ex.now() < rideUntil and not ex.dead and rt.ult.active do
		ex.wait(0.04)
	end
	ultSetPhase("done")
end

local runUltCounter: any
runUltCounter = function(ex: any)
	local u = rt.ult
	u.lockAim = true
	u.buildBias = false
	ex.stopMove()
	if (u.castCount or 0) == 0 or u.castSkill ~= "Death Counter" then
		local tgt = ultUnit(rt.lockCharacter)
		if ex.dead or not rt.ult.active or tgt == nil then
			return
		end
		u.targetChar = tgt.character
		u.castCount = 1
		u.castSkill = "Death Counter"
		u.castAt = ex.now()
		u.cinematicAt = -99
		u.victimChar = nil
		u.victimWasTarget = nil
		u.spareAttempts = 0
		u.spareAt = -99
		u.spareWorked = false
		u.finishCounted = false
		ultSnapAim(tgt.position)
		ex.stopMove()
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		Input.tapKey(ULT_ONE, hHold(0.05, 0.085))
		ultStats.counters += 1
		ultStats.outcome = "counter"
		ultSetPhase("cast")
		ex.wait(0.06)
	end
	local castAt = tonumber(u.castAt) or ex.now()
	local stanceEnd = castAt + 10.75
	local hardEnd = castAt + 24.0
	local first = ultLiveMe()
	local startPos = first ~= nil and first.position or nil
	while ex.now() < hardEnd and not ex.dead and rt.ult.active do
		local now = ex.now()
		local me = ultLiveMe()
		if me == nil then
			break
		end
		local list = ultEnemyList(me)
		local v = u.victimChar
		if u.cinematicAt < 0 then
			if now >= stanceEnd then
				ultSetPhase("stance_end")
				break
			end
			local near = now - castAt >= 0.55 and ultPick(list, false) or nil
			local moved = startPos ~= nil and flat(me.position - startPos).Magnitude or 0
			if near ~= nil and ((moved >= 2.2 and near.flatDistance <= 14) or (near.flatDistance <= 9 and ((me.anchored or me.walkSpeed <= 1) or near.root.Anchored == true or (tonumber(near.humanoid.WalkSpeed) or 16) <= 1))) then
				u.cinematicAt = now
				u.victimChar = near.character
				u.victimWasTarget = near.character == u.targetChar
				v = near.character
			end
		end
		if u.cinematicAt >= 0 then
			ex.stopMove()
			local vh = v ~= nil and v.Parent ~= nil and findHumanoid(v) or nil
			local alive = vh ~= nil and (tonumber(vh.Health) or 0) > 0
			if u.victimWasTarget == true then
				u.phase = "finish"
				if not alive or now - u.cinematicAt > 14.0 then
					break
				end
			else
				u.phase = "spare"
				local attempts = tonumber(u.spareAttempts) or 0
				local since = now - u.cinematicAt
				if not alive or since > 15.0 or (attempts >= 6 and since > 2.6) then
					break
				end
				if attempts > 0 and since >= 0.55 and not me.anchored and me.walkSpeed > 1 then
					u.spareWorked = true
					u.phase = "spared"
					break
				end
				if attempts < 6 and since <= 1.9 and now - (tonumber(u.spareAt) or -99) >= 0.18 then
					u.spareAttempts = attempts + 1
					u.spareAt = now
					Input.tapKey(ULT_R, hHold(0.05, 0.085))
				end
			end
			ex.wait(0.03)
		else
			u.phase = "stance"
			local tgt = ultUnit(rt.lockCharacter)
			local near = ultPick(list, false)
			ultSnapAim(tgt ~= nil and tgt.position or (near ~= nil and near.position or nil))
			ex.stopMove()
			if (u.castCount or 0) < 2 and now - castAt >= 0.65 then
				u.castCount = 2
				Input.tapKey(ULT_ONE, hHold(0.05, 0.085))
			end
			ex.wait(0.03)
		end
	end
	ex.stopMove()
	local v = u.victimChar
	if u.cinematicAt >= 0 and v ~= nil then
		local vh = v.Parent ~= nil and findHumanoid(v) or nil
		local dead = v.Parent == nil or (vh ~= nil and (tonumber(vh.Health) or 1) <= 0)
		if u.victimWasTarget == true then
			if dead and not u.finishCounted then
				u.finishCounted = true
				ultStats.finishes += 1
				ultStats.outcome = "target-down"
			end
		elseif dead then
			u.phase = "finish"
			ultStats.outcome = "counter-kill"
		elseif u.spareWorked or ((tonumber(u.spareAttempts) or 0) > 0 and (u.phase == "spared" or not rt.ult.active)) then
			u.spareWorked = true
			ultStats.spares += 1
			ultStats.outcome = "spared"
		end
	end
	ultSetPhase("done")
end

-- ---------------------------------------------------------------------------
-- Plan definitions. Every plan drives the shared intent layer through ex.
-- ---------------------------------------------------------------------------
local PLANS: { any } = {}
local PLAN_BY_ID: { [string]: any } = {}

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
		maxRange = 9.5,
		maxTime = 1.0,
		cost = 1,
		requirePressure = true,
		run = runStrafeGuard,
	},
	{
		id = "retreat_guard",
		name = "Retreat Reset",
		role = "retreat",
		maxRange = 11.5,
		maxTime = 1.0,
		cost = 1,
		requirePressure = true,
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
		id = "forward_dash",
		name = "Forward Dash",
		role = "dash",
		minRange = FWD_DASH_MIN,
		maxRange = FWD_DASH_MAX,
		maxTime = 2.0,
		cost = 2,
		dashSlots = { "Forward" },
		run = runForwardDash,
	},
	{
		id = "side_catch",
		name = "Side Dash Catch",
		role = "dash",
		minRange = 4.0,
		maxRange = 11.5,
		maxTime = 1.7,
		cost = 2,
		dashSlots = { "Side" },
		run = runSideCatch,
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
		id = "m1_3_normal",
		name = "3M1 > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 2.5,
		cost = 3,
		skills = { "NormalPunch" },
		run = runM1ThreeNormal,
	},
	{
		id = "m1_2_cp_m1_np",
		name = "2M1 > CP > M1 > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.6,
		cost = 4,
		skills = { "ConsecutivePunches", "NormalPunch" },
		run = runM1TwoCpM1Normal,
	},
	{
		id = "cp_uppercut_normal",
		name = "CP > Uppercut > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 4.0,
		cost = 4,
		skills = { "ConsecutivePunches", "Uppercut", "NormalPunch" },
		run = runCpUppercutNormal,
	},
	{
		id = "uppercut_normal",
		name = "Uppercut > Normal Punch",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.1,
		cost = 3,
		skills = { "Uppercut", "NormalPunch" },
		run = runUppercutNormal,
	},
	{
		id = "m1_3_shove",
		name = "3M1 > Shove > M1",
		role = "combo",
		maxRange = 5.6,
		maxTime = 2.7,
		cost = 3,
		skills = { "Shove" },
		run = runM1ThreeShove,
	},
	{
		id = "m1_3_cp",
		name = "3M1 > Consecutive Punches",
		role = "combo",
		maxRange = 5.6,
		maxTime = 2.9,
		cost = 3,
		skills = { "ConsecutivePunches" },
		run = runM1ThreeCp,
	},
	{
		id = "downslam_cp",
		name = "3M1 > Downslam > CP",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.9,
		cost = 3,
		skills = { "ConsecutivePunches" },
		run = runDownslamCp,
	},
	{
		id = "uppercut_catch_shove",
		name = "Uppercut > Side Catch > Shove",
		role = "combo",
		maxRange = 5.6,
		maxTime = 3.8,
		cost = 4,
		skills = { "Uppercut", "Shove" },
		dashSlots = { "Side" },
		run = runUppercutCatchShove,
	},
	{
		id = "shove_poke",
		name = "Shove > M1",
		role = "skill",
		maxRange = 5.6,
		maxTime = 1.7,
		cost = 2,
		skills = { "Shove" },
		run = runShovePoke,
	},
	{
		id = "normal_punch_poke",
		name = "Normal Punch",
		role = "skill",
		maxRange = 6.2,
		maxTime = 1.6,
		cost = 2,
		skills = { "NormalPunch" },
		run = runNormalPunchPoke,
	},
	{
		id = "consecutive_punches",
		name = "Consecutive Punches",
		role = "skill",
		maxRange = 5.8,
		maxTime = 2.1,
		cost = 2,
		skills = { "ConsecutivePunches" },
		run = runConsecutivePunches,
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

local ULT_RECOVER_PLAN: any = {
	id = "ult_recover",
	name = "Awakening Recover",
	role = "ultimate",
	ultimate = true,
	maxTime = 12.5,
	run = runUltRecover,
}

local ULT_COUNTER_PLAN: any = {
	id = "ult_counter",
	name = "Awakening Counter",
	role = "ultimate",
	ultimate = true,
	maxTime = 26.0,
	run = runUltCounter,
}

-- ---------------------------------------------------------------------------
-- Executor helpers exposed to plans
-- ---------------------------------------------------------------------------
local newExecutor: any
newExecutor = function(token: any, entry: any): any
	local ex: {[string]: any} = {
		token = token,
		entry = entry,
		dead = false,
		deadline = nil,
		lastStrikeAt = 0,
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
		local delay = tonumber(sec) or 0.01
		if delay <= 0 then
			ex.check()
			return
		end
		local wake = nowFn() + math.max(0.003, delay)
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
		local lead = en.position + (en.velocity or Vector3.zero) * (snap and 0.055 or 0.035)
		rotateToward(myChar, lead, 6.0)
	end

	function ex.face(duration: any)
		rt.faceUntil = math.max(rt.faceUntil, nowFn() + (duration or 0.2))
	end

	function ex.pollDamage(hp0: any, timeout: any, poll: any)
		if hp0 == nil then
			return false
		end
		local deadline = nowFn() + math.max(0.04, tonumber(timeout) or 0.3)
		local step = math.clamp(tonumber(poll) or 0.011, 0.006, 0.05)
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
		Input.click(hHold(0.04, 0.065))
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		return ex.pollDamage(startHp, timeout or 0.3, 0.011)
	end

	local closeIntoRange: any

	closeIntoRange = function(ex: any, maxRange: any, slack: any): boolean
		local en = sampleEnemy()
		if en == nil then
			return false
		end
		if en.flatDist <= maxRange then
			return true
		end
		if en.flatDist > maxRange + (slack or 1.6) then
			return false
		end
		if ex.dead or not ex.canAct() then
			return false
		end
		ex.setWorldDir(en.dir, false)
		ex.wait(0.012)
		ex.stopMove()
		if ex.dead or not ex.canAct() then
			return false
		end
		en = sampleEnemy()
		return en ~= nil and en.flatDist <= maxRange
	end

	function ex.strike(opts: any)
		opts = opts or {}
		local attempts = tonumber(opts.retries)
		if attempts == nil then
			attempts = STRIKE_RETRIES
		end
		local maxRange = tonumber(opts.range) or STRIKE_RANGE
		local learnedGap = learnedTiming("m1Gap", 0.30, 0.65)
		for attempt = 0, attempts do
			if ex.dead or not ex.canAct() then
				return false
			end
			if not closeIntoRange(ex, maxRange, 1.6) then
				ex.stopMove()
				return false
			end
			local gap = learnedGap or hRange(STRIKE_GAP_MIN, STRIKE_GAP_MAX)
			local nextAt = tonumber(rt.nextM1At) or 0
			if nextAt > nowFn() then
				ex.wait(nextAt - nowFn())
				if ex.dead or not ex.check() then
					return false
				end
				if not ex.canAct() then
					return false
				end
				if not closeIntoRange(ex, maxRange, 1.6) then
					ex.stopMove()
					return false
				end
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
			local en = sampleEnemy()
			if en == nil or en.flatDist > maxRange + 0.25 then
				return false
			end
			local hp0 = ex.targetHealth()
			if hp0 == nil then
				return false
			end
			local hold = hHold(opts.holdMin or 0.032, opts.holdMax or 0.052)
			local clickAt = nowFn()
			rt.nextM1At = clickAt + gap
			ex.lastStrikeAt = clickAt
			Input.click(hold)
			if ex.entry ~= nil then
				ex.entry.attempted = true
			end
			local timeout = opts.hitTimeout or math.min(0.24, math.max(0.11, gap * 0.6))
			local hit = ex.pollDamage(hp0, timeout, 0.010)
			if hit then
				if opts.noSettle then
					ex.wait(hRange(0.003, 0.006))
					return not ex.dead
				end
				local elapsed = nowFn() - clickAt
				local settle = math.clamp(gap - elapsed, 0.012, 0.22)
				ex.wait(settle)
				return not ex.dead
			end
			rt.nextM1At = 0
			if attempt < attempts then
				ex.wait(hRange(0.04, 0.06) + attempt * 0.04)
			end
		end
		return false
	end

	function ex.stepIn(duration: any)
		if ex.dead then
			return
		end
		local en = sampleEnemy()
		if en == nil or en.flatDist <= 3.25 or en.flatDist > STRIKE_RANGE + 1.4 then
			return
		end
		ex.setWorldDir(en.dir, false)
		ex.wait(tonumber(duration) or 0.008)
		ex.stopMove()
	end

	function ex.m1Chain(count: any, opts: any)
		count = math.clamp(math.floor(tonumber(count) or 1), 1, 6)
		local base = opts or {}
		local landed = 0
		for i = 1, count do
			if ex.dead then
				return false
			end
			if base.advance ~= false and i > 1 then
				local en = sampleEnemy()
				if en == nil then
					return landed > 0
				end
				if en.flatDist > STEP_IN_DIST then
					ex.stepIn(hRange(0.006, 0.01))
				end
			end
			if not ex.canAct() then
				return landed > 0
			end
			local stepOpts: any = {}
			for key, value in pairs(base) do
				stepOpts[key] = value
			end
			if i < count or base.fastLast == true then
				stepOpts.noSettle = true
			end
			local ok = ex.strike(stepOpts)
			if not ok and not ex.dead and ex.canAct() then
				local en = sampleEnemy()
				if en ~= nil then
					if en.flatDist > 3.2 then
						ex.stepIn(hRange(0.008, 0.014))
					end
					ok = ex.strike(stepOpts)
				end
			end
			if ok then
				landed += 1
			elseif ex.dead then
				return false
			end
		end
		return landed > 0
	end

	function ex.skillStrike(name: any, timeout: any, opts: any)
		opts = opts or {}
		if ex.dead or not ex.canAct() then
			return false
		end
		local code = SKILL_KEYS[name]
		if code == nil then
			return false
		end
		if not ex.slotReady(name) then
			return false
		end
		local maxRange = tonumber(opts.range) or (STRIKE_RANGE + 0.5)
		if not closeIntoRange(ex, maxRange, 1.6) then
			ex.stopMove()
			return false
		end
		ex.stopMove()
		ex.face(tonumber(opts.face) or 0.5)
		ex.align(true)
		if opts.beforeWait ~= nil then
			ex.wait(opts.beforeWait)
			if ex.dead or not ex.canAct() then
				return false
			end
			ex.align(true)
		end
		local en = sampleEnemy()
		if en == nil or en.flatDist > maxRange + 0.3 then
			return false
		end
		local hp0 = ex.targetHealth()
		if hp0 == nil then
			return false
		end
		local holdMin = tonumber(opts.holdMin) or 0.03
		local holdMax = tonumber(opts.holdMax) or 0.05
		if name == "ConsecutivePunches" and opts.holdMin == nil then
			holdMin = 0.14
			holdMax = 0.19
		end
		local hold = hHold(holdMin, holdMax)
		Input.tapKey(code, hold)
		markSkillUsed(name)
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		local hit = ex.pollDamage(hp0, timeout or 0.34, 0.010)
		if hit then
			if opts.noSettle ~= true then
				local settle = tonumber(opts.afterHit)
				if settle == nil then
					settle = hRange(0.015, 0.028)
				end
				ex.wait(settle)
			end
			return not ex.dead
		end
		return false
	end

	function ex.uppercutStrike()
		return ex.skillStrike("Uppercut", 0.36, {
			range = STRIKE_RANGE + 0.6,
			face = 0.5,
			beforeWait = hRange(0.004, 0.008),
			afterHit = hRange(0.012, 0.022),
		})
	end

	function ex.downslamStrike()
		if ex.dead or not ex.canAct() then
			return false
		end
		if not closeIntoRange(ex, STRIKE_RANGE + 0.4, 1.4) then
			ex.stopMove()
			return false
		end
		if not ex.m1Chain(3, { fastLast = true }) then
			return false
		end
		if ex.dead or not ex.canAct() then
			return false
		end
		local dueAt = tonumber(rt.nextM1At) or nowFn()
		local jumpLead = learnedTiming("jumpToM1", 0.02, 0.11) or hRange(0.03, 0.06)
		local jumpAt = dueAt - jumpLead
		if jumpAt > nowFn() then
			ex.wait(jumpAt - nowFn())
		end
		if ex.dead or not ex.canAct() then
			return false
		end
		local en = sampleEnemy()
		if en == nil or en.flatDist > STRIKE_RANGE + 0.95 then
			if not closeIntoRange(ex, STRIKE_RANGE + 0.85, 1.2) then
				ex.stopMove()
				return false
			end
		end
		ex.stopMove()
		ex.face(0.55)
		ex.align(true)
		local tapHold = hHold(0.028, 0.045)
		Input.tapKey(SPACE, tapHold)
		ex.wait(0.004)
		ex.face(0.55)
		ex.align(true)
		return ex.strike({
			range = STRIKE_RANGE + 0.9,
			retries = 1,
			hitTimeout = 0.28,
			holdMin = 0.032,
			holdMax = 0.052,
		})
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
		local hold = hHold(0.028, 0.045)
		Input.tapKey(code, hold)
		markSkillUsed(name)
		ex.wait(hRange(afterMin or 0.008, afterMax or 0.02))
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

	function ex.beginDash(slot: any, worldDir: any, leadTime: any)
		if ex.dead or not ex.check() then
			return false
		end
		if not ex.dashReady(slot) or not ex.dashAllowed(slot) then
			return false
		end
		if slot == "Forward" then
			local en0 = sampleEnemy()
			if en0 == nil or en0.flatDist < FWD_DASH_MIN or en0.flatDist > FWD_DASH_MAX then
				ex.stopMove()
				return false
			end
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
		local me0 = sampleMe()
		local startPos = me0 ~= nil and me0.position or Vector3.zero
		local lead = tonumber(leadTime)
		if lead == nil then
			lead = hRange(0.03, 0.05)
		end
		ex.wait(lead)
		if ex.dead or not ex.check() or not ex.canAct() then
			ex.stopMove()
			return false
		end
		if slot == "Forward" then
			local en1 = sampleEnemy()
			if en1 == nil or en1.flatDist < FWD_DASH_MIN or en1.flatDist > FWD_DASH_MAX then
				ex.stopMove()
				return false
			end
		end
		local beforeFwd = nil
		if slot == "Forward" then
			local ch0 = LocalPlayer.Character
			if ch0 ~= nil then
				beforeFwd = ch0:GetAttribute("JustForwardDashed")
			end
		end
		local hold = hHold(0.032, 0.05)
		Input.tapKey(Q, hold)
		local deadline = nowFn() + (slot == "Forward" and 0.26 or 0.10)
		local dashed = false
		while nowFn() < deadline do
			if ex.dead or not ex.check() then
				ex.stopMove()
				return false
			end
			local m2 = sampleMe()
			if m2 ~= nil then
				local speed = (m2.velocity or Vector3.zero).Magnitude
				if slot == "Forward" then
					if speed >= 42 then
						dashed = true
						break
					end
				else
					local moved = flat(m2.position - startPos).Magnitude
					if moved >= 1.5 or speed >= 35 then
						dashed = true
						break
					end
				end
			end
			if slot == "Forward" then
				local ch = LocalPlayer.Character
				if ch ~= nil then
					local att = ch:GetAttribute("JustForwardDashed")
					if att ~= nil and att ~= false and att ~= beforeFwd then
						dashed = true
						break
					end
				end
			end
			ex.wait(0.008)
		end
		if not dashed then
			rt.dashReadyAt[slot] = nowFn() + 0.35
			ex.stopMove()
			return false
		end
		markDashUsed(slot)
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
			local guardNow = guardUp == true and enemyPressure(en, nowFn(), 6.0)
			ex.setWorldDir(en.dir, guardNow)
			ex.wait(hRange(0.012, 0.02))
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
		local dir = dirFlat(me.position, en.position + en.velocity * 0.08)
		if dir == Vector3.zero then
			dir = en.dir
		end
		local right = Vector3.new(-dir.Z, 0, dir.X)
		local sideSign = hChance(0.5) and 1 or -1
		if not ex.beginDash("Side", right * sideSign) then
			ex.stopMove()
			return false
		end
		local untilAt = nowFn() + (tonumber(timeout) or 0.34)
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
			if e2.flatDist <= (stopDist or 4.6) then
				arrived = true
				break
			end
			local d2 = flat(e2.position + e2.velocity * 0.06 - m2.position)
			if d2.Magnitude > 0.05 then
				ex.setWorldDir(d2.Unit, false)
			end
			ex.wait(hRange(0.008, 0.012))
		end
		ex.stopMove()
		return arrived
	end

	function ex.nudgeToward(duration: any, guardUp: any)
		local untilAt = nowFn() + (tonumber(duration) or 0.1)
		while nowFn() < untilAt do
			if ex.dead or not ex.canAct() then
				break
			end
			local en = sampleEnemy()
			if en == nil then
				break
			end
			local guardNow = guardUp == true and enemyPressure(en, nowFn(), 6.0)
			ex.setWorldDir(en.dir, guardNow)
			ex.wait(hRange(0.012, 0.02))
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
		ex.stepIn(hRange(0.006, 0.01))
		if not ex.strike({ range = STRIKE_RANGE + 0.5, retries = 1 }) then
			return
		end
		if ex.dead or not ex.canAct() then
			return
		end
		en = ex.enemy()
		if en == nil then
			return
		end
		if en.flatDist > STRIKE_RANGE + 0.35 then
			ex.stepIn(hRange(0.008, 0.012))
			en = ex.enemy()
			if en == nil or en.flatDist > STRIKE_RANGE + 0.5 then
				return
			end
		end
		if en.blocked and ex.slotReady("NormalPunch") then
			ex.face(0.5)
			ex.align(true)
			ex.skillStrike("NormalPunch", 0.5, { range = STRIKE_RANGE + 0.65, afterHit = hRange(0.04, 0.08) })
			return
		end
		ex.face(0.42)
		ex.align(true)
		ex.strike({ range = STRIKE_RANGE + 0.45, retries = 1 })
	end

	return ex
end
-- ---------------------------------------------------------------------------
-- Reward attribution and learning
-- ---------------------------------------------------------------------------
local entryActive: any
entryActive = function(e: any, now: any)
	if e == nil then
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
		local e = rt.trail[i]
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
		local e = rt.trail[i]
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

local creditDeath: any

creditDeath = function(now: any)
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

local countContexts: any

countContexts = function()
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

local banditUpdate: any

banditUpdate = function(ctxKey: any, planId: any, reward: any)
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

local extrasCall: any

extrasCall = function(name: any, ...: any): any
	local extras = SSF.Extras
	if type(extras) ~= "table" then
		return nil
	end
	local fn = extras[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, value = pcall(fn, ...)
	if not ok then
		return nil
	end
	return value
end

local settleEntry: any

settleEntry = function(e: any, now: any)
	if type(e) ~= "table" or e.settled then
		return
	end
	e.settled = true
	local dealt = e.dealt or 0
	local taken = e.taken or 0
	extrasCall("notePlanSettled", e.planId, dealt, taken)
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
		local e = rt.trail[i]
		if type(e) == "table" and e.endedAt ~= nil and now - e.endedAt > TAIL_WINDOW then
			settleEntry(e, now)
			table.remove(rt.trail, i)
		end
	end
	while #rt.trail > MAX_TRAIL do
		local removed = false
		for i = 1, #rt.trail do
			local e = rt.trail[i]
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

local finishEntry: any

finishEntry = function(now: any)
	local e = rt.activeEntry
	if e ~= nil and e.endedAt == nil then
		e.endedAt = now
	end
	rt.activeEntry = nil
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

-- ---------------------------------------------------------------------------
-- Context, bias, selection
-- ---------------------------------------------------------------------------
local buildContext: any
buildContext = function(me: any, target: any, enemies: any)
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
		if d <= 8.5 then
			local threatening = dashing or closing >= 15 or (now - (rt.lastSelfDamageAt or -99)) <= 0.65
			if not threatening and d <= 5.2 and myPos ~= nil and target.position ~= nil then
				local toMe = flat(myPos - target.position)
				local look = target.look
				if toMe.Magnitude > 0.05 and look ~= nil and look.Magnitude > 0.05 then
					threatening = look.Unit:Dot(toMe.Unit) >= 0.15
				end
			end
			pressure = threatening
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

local trainingFocusActive: any

trainingFocusActive = function()
	local brainCfg = CONFIG.Brain
	if brainCfg == nil or state.training ~= true then
		return false
	end
	return brainCfg.LearnEverything == false
end

local planFocusAllowed: any

planFocusAllowed = function(planId: any)
	local brainCfg = CONFIG.Brain
	if brainCfg == nil or brainCfg.LearnEverything ~= false then
		return true
	end
	local categories = PLAN_CATEGORIES[planId]
	if categories == nil then
		return false
	end
	local trainTypes = brainCfg.TrainTypes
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

local planEligible: any

planEligible = function(plan: any, ctx: any, now: any, skipRange: any)
	local f = CONFIG.Fights
	if f == nil then
		return false
	end
	if ctx.selfStunned then
		return false
	end
	if plan.heroOnly and currentMoveset() ~= "StrongestHero" then
		return false
	end
	if plan.guard and f.GuardApproach == false then
		return false
	end
	if plan.tech and f.UseTechs == false then
		return false
	end
	if plan.needsSkills and f.UseSkills == false then
		return false
	end
	if plan.needsSkills and currentMoveset() ~= "StrongestHero" then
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
	if skipRange ~= true and (ctx.distance < plan.minRange or ctx.distance > plan.maxRange) then
		return false
	end
	return true
end

local planBias: any

planBias = function(plan: any, c: any)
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
			b = 0.04 + 0.05 * agg
			if blocking then
				b += 0.05
			end
		elseif d <= 9.5 then
			b = 0.42 + 0.14 * agg
			if guard then
				b += 0.04 * def
			end
		elseif d <= 18 then
			b = 0.62 + 0.16 * agg
		else
			b = 0.95 + 0.16 * agg
		end
		if guard then
			if pressure then
				b += 0.10
			else
				b -= 0.08
			end
		elseif pressure then
			b -= 0.04
		else
			b += 0.06
		end
		if blocking and not guard then
			b -= 0.10
		end
	elseif id == "strafe_guard" then
		b = 0.06 + 0.12 * def
		if blocking then
			b += 0.10
		end
		if stunned then
			b -= 0.30
		end
		if pressure then
			b += 0.08
		end
	elseif id == "retreat_guard" then
		b = 0.06 + 0.24 * def
		if lowHp then
			b += 0.32
		end
		if c.crowd then
			b += 0.18
		end
		if enemyLow and not lowHp then
			b -= 0.26
		end
		if stunned then
			b -= 0.40
		end
		if pressure then
			b += 0.10
		end
	elseif id == "bait_guard" then
		b = 0.04 + 0.08 * def
		if blocking then
			b += 0.16
		end
		if pressure then
			b += 0.06
		end
		if stunned then
			b -= 0.50
		end
		if enemyLow then
			b -= 0.15
		end
		if d > 6.5 then
			b -= 0.18
		end
	elseif id == "forward_dash" then
		local ramp = math.clamp((d - FWD_DASH_MIN) / 4.0, 0, 1)
		b = 0.64 + 0.20 * agg + 0.36 * ramp
		if d > FWD_DASH_MAX - 3.0 then
			b -= (d - (FWD_DASH_MAX - 3.0)) * 0.07
		end
		if blocking then
			b += 0.16
		end
		if airborne then
			b += 0.14
		end
		if stunned then
			b += 0.10
		end
		local closing = tonumber(c.closing) or 0
		if closing <= -8 then
			b += 0.14
		elseif closing >= 12 then
			b -= 0.20
		end
		if c.dashing == true then
			if closing < 6 then
				b += 0.06
			else
				b -= 0.08
			end
		end
	elseif id == "side_catch" then
		b = 0.78 + 0.24 * agg
		if blocking then
			b += 0.24
		end
		if pressure then
			b += 0.10
		end
		if stunned then
			b -= 0.32
		end
		if enemyLow then
			b += 0.08
		end
		if d > 9 then
			b -= 0.12
		end
	elseif id == "side_evade" then
		b = 0.38 + 0.2 * def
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
		b = 0.68 + 0.15 * agg
		if blocking then
			b -= 0.28
		end
		if enemyLow then
			b += 0.08
		end
		if stunned then
			b += 0.06
		end
	elseif id == "m1_four" then
		b = 0.74 + 0.15 * agg
		if enemyLow then
			b += 0.12
		end
		if blocking then
			b -= 0.28
		end
		if stunned then
			b += 0.06
		end
	elseif id == "m1_3_normal" then
		b = 0.90 + 0.16 * agg
		if blocking then
			b += 0.10
		end
		if stunned then
			b += 0.05
		end
		if enemyLow then
			b += 0.06
		end
		if airborne then
			b -= 0.35
		end
	elseif id == "m1_2_cp_m1_np" then
		b = 0.96 + 0.18 * agg
		if blocking then
			b += 0.08
		end
		if stunned then
			b += 0.10
		end
		if enemyLow then
			b += 0.10
		end
		if airborne then
			b -= 0.50
		end
	elseif id == "cp_uppercut_normal" then
		b = 0.98 + 0.18 * agg
		if blocking then
			b += 0.12
		end
		if stunned then
			b += 0.10
		end
		if enemyLow then
			b += 0.12
		end
		if airborne then
			b -= 0.50
		end
	elseif id == "uppercut_normal" then
		b = 0.92 + 0.16 * agg
		if blocking then
			b += 0.08
		end
		if stunned then
			b += 0.08
		end
		if enemyLow then
			b += 0.10
		end
		if airborne then
			b -= 0.65
		end
	elseif id == "m1_3_shove" then
		b = 0.88 + 0.16 * agg
		if blocking then
			b += 0.28
		end
		if stunned then
			b += 0.04
		end
		if enemyLow then
			b += 0.06
		end
		if airborne then
			b -= 0.40
		end
	elseif id == "m1_3_cp" then
		b = 0.94 + 0.18 * agg
		if blocking then
			b -= 0.18
		end
		if stunned then
			b += 0.10
		end
		if enemyLow then
			b += 0.10
		end
		if airborne then
			b -= 0.20
		end
	elseif id == "downslam_cp" then
		b = 1.00 + 0.20 * agg
		if blocking then
			b += 0.22
		end
		if stunned then
			b += 0.14
		end
		if enemyLow then
			b += 0.10
		end
		if airborne then
			b -= 0.75
		end
	elseif id == "uppercut_catch_shove" then
		b = 0.98 + 0.20 * agg
		if blocking then
			b += 0.14
		end
		if stunned then
			b += 0.06
		end
		if enemyLow then
			b += 0.08
		end
		if pressure then
			b += 0.06
		end
		if airborne then
			b -= 0.50
		end
	elseif id == "shove_poke" then
		b = 0.74 + 0.18 * agg
		if blocking then
			b += 0.28
		end
		if stunned then
			b += 0.06
		end
		if enemyLow then
			b += 0.08
		end
		if airborne then
			b -= 0.40
		end
	elseif id == "normal_punch_poke" then
		b = 0.80 + 0.18 * agg
		if blocking then
			b += 0.30
		end
		if stunned then
			b += 0.04
		end
		if enemyLow then
			b += 0.10
		end
		if airborne then
			b -= 0.30
		end
	elseif id == "consecutive_punches" then
		b = 0.72 + 0.16 * agg
		if blocking then
			b -= 0.20
		end
		if stunned then
			b += 0.12
		end
		if enemyLow then
			b += 0.08
		end
		if airborne then
			b -= 0.20
		end
	end
	local u = rt.ult
	if u ~= nil and u.buildBias == true then
		if
			id == "forward_dash"
			or id == "side_catch"
			or id == "m1_chain_3"
			or id == "m1_four"
			or id == "m1_3_normal"
			or id == "m1_2_cp_m1_np"
			or id == "cp_uppercut_normal"
			or id == "uppercut_normal"
			or id == "m1_3_shove"
			or id == "m1_3_cp"
			or id == "downslam_cp"
			or id == "uppercut_catch_shove"
			or id == "shove_poke"
			or id == "normal_punch_poke"
			or id == "consecutive_punches"
		then
			b += 0.22
		elseif id == "approach" or id == "guard_approach" then
			b += 0.18
		elseif id == "retreat_guard" or id == "bait_guard" or id == "strafe_guard" or id == "side_evade" then
			b -= 0.22
		end
	end
	return b
end

local ucbScore: any

ucbScore = function(entry: any, totalN: any, c: any)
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

local learnedBonus: any

learnedBonus = function(plan: any)
	if CONFIG.Brain == nil then
		return 0
	end
	local learnOn = CONFIG.Brain.LearnFromMe == true or (CONFIG.Recorder ~= nil and CONFIG.Recorder.Enabled == true)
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
	local weight = math.clamp(tonumber(CONFIG.Brain.PatternWeight) or 0.45, 0, 2) * 1.5
	return weight * math.clamp(bonus, 0, 1)
end

local adaptBonus: any

adaptBonus = function(planId: any, ctx: any): number
	local bonus = extrasCall("adaptBias", planId, ctx)
	if type(bonus) ~= "number" or bonus ~= bonus then
		return 0
	end
	return math.clamp(bonus, -0.6, 0.6)
end

local practiceTargetId: any

practiceTargetId = function(): any
	local id = extrasCall("practiceTarget")
	if type(id) == "string" and PLAN_BY_ID[id] ~= nil then
		return id
	end
	return nil
end

local eligibleTotalN: any

eligibleTotalN = function(cxt: any, eligible: any)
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

local selectPlan: any

selectPlan = function(ctx: any, now: any)
	local practiceId = practiceTargetId()
	if practiceId ~= nil then
		local targetPlan = PLAN_BY_ID[practiceId]
		if targetPlan ~= nil and planEligible(targetPlan, ctx, now) then
			return targetPlan
		end
		local bestUtility = nil
		local bestUtilityBias = -math.huge
		for _, plan in ipairs(PLANS) do
			if UTILITY_PLANS[plan.id] == true and planEligible(plan, ctx, now) then
				local bias = planBias(plan, ctx)
				if bias > bestUtilityBias then
					bestUtilityBias = bias
					bestUtility = plan
				end
			end
		end
		return bestUtility
	end
	local eligible = {}
	local biases = {}
	local pool = {}
	local focusOn = trainingFocusActive()
	local fallback = {}
	for _, plan in ipairs(PLANS) do
		if planEligible(plan, ctx, now) then
			local allowed = not focusOn or planFocusAllowed(plan.id)
			if allowed then
				eligible[#eligible + 1] = plan
				local bias = planBias(plan, ctx)
				biases[plan.id] = bias
				if bias >= 0.35 then
					pool[#pool + 1] = plan
				end
			elseif focusOn and UTILITY_PLANS[plan.id] == true then
				fallback[#fallback + 1] = plan
			end
		elseif focusOn and UTILITY_PLANS[plan.id] == true and planEligible(plan, ctx, now, true) then
			fallback[#fallback + 1] = plan
		end
	end
	if #eligible == 0 and focusOn and #fallback > 0 then
		local bestFallback = nil
		local bestFallbackBias = -math.huge
		for _, plan in ipairs(fallback) do
			local bias = planBias(plan, ctx)
			biases[plan.id] = bias
			if bias > bestFallbackBias then
				bestFallbackBias = bias
				bestFallback = plan
			end
		end
		if bestFallback ~= nil then
			return bestFallback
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
		local score = ucbScore(entry, totalN, c) + (biases[plan.id] or 0) + learnedBonus(plan) + adaptBonus(plan.id, ctx) + hRange(-0.01, 0.01)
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

local targetMode: any

targetMode = function()
	if CONFIG.Fights ~= nil and CONFIG.Fights.TargetMode == "Target" then
		return "Target"
	end
	return "Auto"
end

local targetKey: any

targetKey = function()
	if CONFIG.Fights ~= nil then
		return tostring(CONFIG.Fights.TargetKey or "")
	end
	return ""
end

local resolveTargetInfo: any

resolveTargetInfo = function(preferStunned: any)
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

local currentContext: any

currentContext = function()
	local me = safeMe()
	local target = resolveTargetInfo(true)
	local enemies = safeEnemies()
	return buildContext(me, target, enemies)
end

local cancelPlan: any

cancelPlan = function(now: any, releaseKeys: any)
	restoreAutoRotate()
	state.gen += 1
	rt.runner = nil
	rt.active = nil
	finishEntry(now)
	clearIntent(releaseKeys ~= false)
	rt.faceUntil = 0
	rt.nextM1At = 0
end

local ultTick: any
ultTick = function(now: any)
	local u = rt.ult
	if u == nil then
		return
	end
	local active = ultUpdateState(now)
	local enabled, cfgMode, threshold = ultConfigParts()
	if not enabled then
		if u.gPending or u.engaged or u.lockAim or u.buildBias then
			u.gPending = false
			u.engaged = false
			u.mode = ""
			u.lockAim = false
			u.buildBias = false
			u.phase = "idle"
			if rt.active ~= nil and rt.active.ultimate == true then
				cancelPlan(now, true)
			end
		end
		return
	end
	local me = ultLiveMe()
	if me == nil then
		u.gPending = false
		return
	end
	local mode = cfgMode
	if cfgMode == "Auto" then
		mode = me.hpRatio <= threshold and "recover" or "counter"
	end
	if active then
		u.gPending = false
		u.buildBias = false
		if u.planDone then
			u.lockAim = false
		elseif not u.engaged then
			u.engaged = true
			u.mode = mode
			u.lockAim = true
			u.phase = "engage"
			ultStats.casts += 1
			ultStats.outcome = mode == "recover" and "recovering" or "counter"
			if rt.runner ~= nil or rt.active ~= nil then
				cancelPlan(now, true)
			end
		end
		return
	end
	if u.engaged then
		u.engaged = false
		u.mode = ""
		u.phase = "idle"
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

local decide: any

decide = function(now: any)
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
		local u = rt.ult
		if u ~= nil and u.active == true and u.engaged == true and u.mode ~= "counter" and u.phase ~= "done" and u.phase ~= "wait_enemy" then
			return ULT_RECOVER_PLAN, buildContext(me, nil, rt.enemies)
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
	local u = rt.ult
	if u ~= nil and u.active == true and u.engaged == true then
		if u.phase == "done" then
			u.planDone = true
			u.engaged = false
			u.lockAim = false
			u.buildBias = false
			u.mode = ""
			u.phase = "idle"
		elseif u.mode == "counter" then
			return ULT_COUNTER_PLAN, ctx
		else
			return ULT_RECOVER_PLAN, ctx
		end
	end
	local plan = selectPlan(ctx, now)
	if plan == nil then
		return nil, nil
	end
	return plan, ctx
end

local launchPlan: any

launchPlan = function(plan: any, ctx: any, now: any)
	state.gen += 1
	local token = state.gen
	rt.active = plan
	stats.lastPlan = plan.id
	extrasCall("notePlanLaunched", plan.id)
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
		local evicted = table.remove(rt.trail, 1)
		if evicted ~= nil and evicted ~= rt.activeEntry then
			settleEntry(evicted, now)
		end
	end
	local co = coroutine.create(function()
		plan.run(newExecutor(token, entry))
	end)
	rt.runner = { co = co, token = token, wakeAt = now }
end

local resumeRunner: any

resumeRunner = function(now: any)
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
		rt.nextDecisionAt = 0
		return
	end
	if coroutine.status(r.co) == "dead" then
		rt.runner = nil
		rt.active = nil
		finishEntry(now)
		clearIntent(false)
		rt.nextDecisionAt = 0
	else
		r.wakeAt = tonumber(wakeAt) or now
	end
end

local stepFight: any

stepFight = function(now: any)
	local launches = 0
	while true do
		local r = rt.runner
		if r ~= nil then
			if r.token ~= state.gen then
				rt.runner = nil
				finishEntry(now)
			elseif now >= r.wakeAt then
				resumeRunner(now)
			end
		end
		if rt.runner ~= nil or launches >= PLAN_LAUNCHES_PER_TICK then
			break
		end
		local plan, ctx = decide(now)
		if plan == nil or ctx == nil then
			break
		end
		local allowed = true
		if plan.ultimate ~= true and humanizeOn() and apm ~= nil then
			local okGov, can = pcall(function()
				return apm:tryConsume(1, now)
			end)
			allowed = okGov and can == true
		end
		if not allowed then
			break
		end
		launchPlan(plan, ctx, now)
		launches += 1
		resumeRunner(now)
		if rt.runner ~= nil then
			break
		end
	end
end

-- ---------------------------------------------------------------------------
-- Perception and session bookkeeping
-- ---------------------------------------------------------------------------
local perception: any
perception = function(now: any)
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

local onHeartbeat: any

onHeartbeat = function(dt: any)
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
		local ultPending = rt.ult ~= nil and (rt.ult.active or rt.ult.engaged or rt.ult.lockAim or rt.ult.buildBias)
		if rt.sessionActive or rt.runner ~= nil or rt.active ~= nil or #rt.trail > 0 or next(desired) ~= nil or guardDesired or ultPending then
			cancelPlan(now, true)
			settleTrail(now)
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
		ultTick(now)
		flushTrail(now)
		stepFight(now)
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
local legacyAimTick: any
legacyAimTick = function(step: any)
	local target = rt.lockCharacter
	if target == nil or target.Parent == nil then
		return
	end
	local targetRoot = target:FindFirstChild("UpperTorso") or target:FindFirstChild("Torso") or target:FindFirstChild("Head") or target:FindFirstChild("HumanoidRootPart")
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
		pcall(World.rotateCameraToward, camera, targetPos, 32 * step)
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
	pcall(World.rotateRootToward, myChar, targetPos, 46 * step)
end

local aimTick: any

aimTick = function(dt: any)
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
	if rt.ult ~= nil and (rt.ult.lockAim == true or (rt.ult.active == true and rt.ult.engaged == true)) then
		aim.rootVel = 0
		aim.camVel = 0
		aim.character = nil
		return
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
	local tRoot = targetChar:FindFirstChild("UpperTorso") or targetChar:FindFirstChild("Torso") or targetChar:FindFirstChild("Head") or targetChar:FindFirstChild("HumanoidRootPart")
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
		aim.reactAt = now + hRange(HUMAN_AIM.reactMin, HUMAN_AIM.reactMax)
		aim.nextGlanceAt = now + hRange(0.9, 2.2)
	end
	local focused = now < rt.faceUntil
	if (not focused) and now < aim.reactAt then
		aim.rootVel = 0
		return
	end
	local tPos = tRoot.Position
	local tVel = tRoot.AssemblyLinearVelocity
	local lead = focused and 0.06 or 0.04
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
		elseif (not focused) and math.abs(dRoot) < 0.035 and math.abs(aim.lastRootDelta) >= 0.055 and hChance(0.06) then
			local s = aim.lastRootDelta >= 0 and 1 or -1
			aim.overshoot = s * hRange(0.02, 0.045)
			aim.overshootUntil = now + hRange(0.05, 0.1)
		end
		local dead = focused and HUMAN_AIM.rootFocusDead or HUMAN_AIM.rootDead
		local speedBonus = 0.6 * math.min(1, tVel.Magnitude / 40)
		local rate = focused and HUMAN_AIM.rootFocusRate or (HUMAN_AIM.rootRate + speedBonus)
		local targetVel = 0
		if math.abs(dRoot) > dead then
			targetVel = math.clamp(dRoot * 12.0, -rate, rate)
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
				local targetVel = math.clamp(dCam * 8.0, -HUMAN_AIM.camRate, HUMAN_AIM.camRate)
				aim.camVel += (targetVel - aim.camVel) * math.min(1, step * 18)
				if math.abs(aim.camVel) > 0.002 then
					pcall(World.turnCamera, camera, aim.camVel * step)
				end
			else
				aim.camVel *= 0.8
			end
		end
	end
end

local onRender: any

onRender = function(dt: any)
	aimTick(dt)
	if not state.started then
		return
	end
	local fightCfg = CONFIG.Fights
	if fightCfg == nil or fightCfg.Enabled ~= true then
		return
	end
	local now = nowFn()
	if rt.runner ~= nil or rt.active ~= nil or #rt.trail > 0 then
		stepFight(now)
	end
end

-- ---------------------------------------------------------------------------
-- Persistence
-- ---------------------------------------------------------------------------
local fsFunction: any
fsFunction = function(name: any)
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

local copyContexts: any

copyContexts = function(source: any): any
	local out = {}
	if type(source) ~= "table" then
		return out
	end
	for key, plans in pairs(source) do
		if type(key) == "string" and type(plans) == "table" then
			local planCopy = {}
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
		contexts = copyContexts(bandit.contexts),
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
	local newContexts = {}
	local contextCount = 0
	if type(rawContexts) ~= "table" then
		return newContexts, 0
	end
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
	return newContexts, contextCount
end

local applyLoaded: any

applyLoaded = function(decoded: any)
	if type(decoded) ~= "table" then
		return false
	end
	local newContexts = cleanContexts(decoded.contexts)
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

local readSave: any

readSave = function(path: any)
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
	renderConn = RunService.RenderStepped:Connect(onRender)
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
	settleTrail(now)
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
		settleTrail(now)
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

function Brain.setUltimate(value: any, mode: any)
	local f = CONFIG.Fights
	if f == nil then
		return false, "Auto"
	end
	if value ~= nil then
		f.UseUltimate = value == true
		if not f.UseUltimate then
			local now = nowFn()
			local u = rt.ult
			if u ~= nil then
				if rt.active ~= nil and rt.active.ultimate == true then
					cancelPlan(now, true)
				end
				u.engaged = false
				u.mode = ""
				u.lockAim = false
				u.buildBias = false
				u.gPending = false
				u.phase = "idle"
				u.castCount = 0
				u.castSkill = ""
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
	local now = nowFn()
	cancelPlan(now, true)
	settleTrail(now)
	resetSession()
	bandit.contexts = {}
	stats = defaultStats()
	updatesSinceSave = 0
	dirty = true
	return Brain.save()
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

local policyPayload: any

policyPayload = function(decoded: any)
	if type(decoded) ~= "table" then
		return nil
	end
	local payload = decoded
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
	local rawContexts = 0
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
	local addedContexts = 0
	local mergedPlans = 0
	for key, plans in pairs(incoming) do
		local target = bandit.contexts[key]
		if type(target) ~= "table" then
			if countContexts() < MAX_CONTEXTS then
				bandit.contexts[key] = plans
				addedContexts += 1
				for _ in pairs(plans) do
					mergedPlans += 1
				end
			end
		else
			for planId, entry in pairs(plans) do
				local existing = target[planId]
				local nIn = tonumber(entry.n) or 0
				local mIn = tonumber(entry.mean) or 0
				if type(existing) == "table" then
					local nOld = tonumber(existing.n) or 0
					local mOld = tonumber(existing.mean) or 0
					local total = nOld + nIn
					if total > 0 then
						local weighted = (nOld * mOld + nIn * mIn) / total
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

function Brain.importPolicy(decoded: any, mode: any): (boolean, string)
	local payload = policyPayload(decoded)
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
	local now = nowFn()
	local ctx = currentContext()
	local cxt = bandit.contexts[ctx.key]
	local c = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.06, 0, 3)
	local practiceId = practiceTargetId()
	local practicePlan = practiceId ~= nil and PLAN_BY_ID[practiceId] or nil
	local practiceUsable = practicePlan ~= nil and planEligible(practicePlan, ctx, now)
	local focusOn = practiceId == nil and trainingFocusActive()
	local anyFocusedEligible = false
	if focusOn then
		for _, plan in ipairs(PLANS) do
			if planFocusAllowed(plan.id) and planEligible(plan, ctx, now) then
				anyFocusedEligible = true
				break
			end
		end
	end
	local out = {}
	local eligiblePlans = {}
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
		local baseEligible = planEligible(plan, ctx, now)
		local eligible = baseEligible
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
	local totalN = eligibleTotalN(cxt, eligiblePlans)
	for _, row in ipairs(out) do
		local entry = nil
		if type(cxt) == "table" then
			entry = cxt[row.id]
		end
		row.ucb = ucbScore(entry, totalN, c)
	end
	return out
end

SSF.Brain = Brain
