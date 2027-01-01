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
