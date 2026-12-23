-- Brain: humanized fight intents, Hero Hunter move plans, contextual UCB1 learner
local Brain = {}

Brain.onUpdate = nil

local Humanizer = SSF.Humanize
local World = SSF.World
local Input = SSF.Input

local FOLDER = "SigmaAndSkibidiFights"
local SAVE_PATH = FOLDER .. "/brain_v2.json"
local LEGACY_PATH = FOLDER .. "/brain_v1.json"
local DECISION_INTERVAL = 1 / 15
local UPDATE_INTERVAL = 0.52
local UNTRIED_BONUS = 0.16
local MAX_CONTEXTS = 256
local MAX_TRAIL = 8
local TAIL_WINDOW = 0.95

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

local function flat(vector)
	return Vector3.new(vector.X, 0, vector.Z)
end

local function wrapAngle(angle)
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

local function hRange(a, b)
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

local function hHold(a, b)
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

local function hChance(p)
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

local function mistakeChance()
	if not humanizeOn() then
		return 0
	end
	local exploration = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.06, 0, 1)
	return math.clamp(0.006 + exploration * 0.1, 0, 0.08)
end

local function distBucket(d)
	if d <= 5.5 then
		return "P"
	elseif d <= 9.5 then
		return "C"
	elseif d <= 18 then
		return "M"
	end
	return "F"
end

local function hpBucket(ratio)
	if ratio < 0.35 then
		return "L"
	elseif ratio < 0.7 then
		return "M"
	end
	return "H"
end

local function hpRatioOf(info)
	local ratio = tonumber(info.hpRatio)
	if ratio == nil then
		local hp = tonumber(info.health) or 0
		local mx = tonumber(info.maxHealth) or 0
		ratio = mx > 0 and (hp / mx) or 0
	end
	return math.clamp(ratio, 0, 1)
end

local function targetDistance(e)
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

local function clearIntent(hardStop)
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

local function keysToward(worldDir, camLook, camRight)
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

local function skillCooldownOf(name)
	local tableCfg = CONFIG.Fights and CONFIG.Fights.SkillCooldowns
	local value = type(tableCfg) == "table" and tonumber(tableCfg[name]) or nil
	return math.clamp(value or DEFAULT_SKILL_CD[name] or 15, 0.5, 90)
end

local function dashCooldownOf(slot)
	local f = CONFIG.Fights
	if slot == "Side" then
		return math.clamp(tonumber(f and f.SideDashCooldown) or DEFAULT_SIDE_CD, 0.2, 30)
	end
	return math.clamp(tonumber(f and f.ForwardDashCooldown) or DEFAULT_FWD_CD, 0.5, 30)
end

local function markSkillUsed(name)
	local now = nowFn()
	rt.skillReadyAt[name] = now + skillCooldownOf(name)
end

local function markDashUsed(slot)
	local now = nowFn()
	rt.dashReadyAt[slot] = now + dashCooldownOf(slot)
end

local function findRoot(character)
	if character == nil then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart")
end

local function findHumanoid(character)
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
	return {
		character = ch,
		root = root,
		position = pos,
		flatDist = dist,
		dir = dir,
		velocity = Vector3.new(vel.X, 0, vel.Z),
		look = look,
		hpRatio = maxHealth > 0 and hum.Health / maxHealth or 0,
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

local function dirFlat(fromPos, toPos)
	local d = flat(toPos - fromPos)
	if d.Magnitude < 0.01 then
		return Vector3.zero
	end
	return d.Unit
end

-- ---------------------------------------------------------------------------
-- Plan definitions. Every plan drives the shared intent layer through ex.
-- ---------------------------------------------------------------------------
local PLANS = {}
local PLAN_BY_ID = {}

local function runApproach(guardUp, stopDist, timeout)
	return function(ex)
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

local function runStrafeGuard(ex)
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

local function runRetreatGuard(ex)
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

local function runBaitGuard(ex)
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

local function runKerDash(ex)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	ex.face(0.16)
	ex.align()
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
	ex.beginDash("Forward", dir)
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

local function runHookDash(ex)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	ex.face(0.14)
	ex.align()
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
	ex.beginDash("Side", right * sideSign)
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

local function runSideEvade(ex)
	local en = ex.enemy()
	local me = ex.me()
	if en == nil or me == nil then
		return
	end
	ex.stopMove()
	local right = Vector3.new(-en.dir.Z, 0, en.dir.X)
	local sideSign = hChance(0.5) and 1 or -1
	local side = right * sideSign
	ex.beginDash("Side", side)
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

local function runM1Chain3(ex)
	ex.stopMove()
	ex.face(0.16)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(3, 0.20, 0.29)
end

local function runM1Four(ex)
	ex.stopMove()
	ex.face(0.16)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(3, 0.20, 0.29)
	if ex.dead then
		return
	end
	ex.m1x(1, 0.22, 0.30)
end

local function runM1ThreeSkill(ex, skillName)
	ex.stopMove()
	ex.face(0.18)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(3, 0.20, 0.28, 0.10, 0.17)
	if ex.dead then
		return
	end
	ex.face(0.12)
	ex.align()
	ex.skill(skillName, 0.04, 0.09)
	ex.wait(hRange(0.12, 0.2))
end

local function runM1TwoSkill2(ex)
	ex.stopMove()
	ex.face(0.18)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(2, 0.20, 0.28, 0.10, 0.17)
	if ex.dead then
		return
	end
	ex.face(0.10)
	ex.align()
	ex.skill("LethalWhirlwind", 0.04, 0.08)
	ex.wait(hRange(0.12, 0.2))
end

local function runUppercutInto(ex, waitMin, waitMax, skillName)
	ex.stopMove()
	ex.face(0.24)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(3, 0.20, 0.28, 0.15, 0.21)
	if ex.dead then
		return
	end
	ex.face(0.12)
	ex.align()
	ex.uppercut()
	if ex.dead then
		return
	end
	ex.wait(hRange(waitMin, waitMax))
	if ex.dead then
		return
	end
	ex.face(0.14)
	ex.align()
	ex.skill(skillName, 0.04, 0.09)
	ex.wait(hRange(0.18, 0.28))
end

local function runUppercut112(ex)
	ex.stopMove()
	ex.face(0.24)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(3, 0.20, 0.28, 0.15, 0.21)
	if ex.dead then
		return
	end
	ex.face(0.12)
	ex.align()
	ex.uppercut()
	if ex.dead then
		return
	end
	ex.wait(hRange(0.22, 0.34))
	ex.face(0.14)
	ex.align()
	ex.skill("FlowingWater", 0.04, 0.08)
	ex.wait(hRange(0.36, 0.5))
	if ex.dead then
		return
	end
	ex.face(0.16)
	ex.align()
	local en = ex.enemy()
	local me = ex.me()
	if en ~= nil and me ~= nil then
		if en.flatDist > 5 and ex.dashReady("Side") then
			local d = dirFlat(me.position, en.position + en.velocity * 0.1)
			if d ~= Vector3.zero then
				local right = Vector3.new(-d.Z, 0, d.X)
				local s = hChance(0.5) and 1 or -1
				ex.beginDash("Side", (d * 0.6 + right * s * 0.8).Unit)
				ex.wait(hRange(0.07, 0.11))
			end
		end
		ex.face(0.12)
		ex.align()
		ex.skill("LethalWhirlwind", 0.04, 0.08)
	end
	ex.wait(hRange(0.12, 0.2))
end

local function runDownslam3(ex)
	ex.stopMove()
	ex.face(0.26)
	ex.align()
	ex.wait(hRange(0.05, 0.09))
	ex.m1x(3, 0.20, 0.28, 0.10, 0.16)
	if ex.dead then
		return
	end
	ex.face(0.12)
	ex.align()
	ex.tapKey(SPACE, 0.06, 0.11, 0.03, 0.06)
	if ex.dead then
		return
	end
	ex.setKeys({ S })
	ex.wait(hRange(0.06, 0.10))
	if ex.dead then
		return
	end
	ex.click(0.07, 0.115, 0.05, 0.08)
	ex.setKeys({})
	local settleUntil = ex.now() + 0.3
	while ex.now() < settleUntil do
		if ex.dead then
			return
		end
		local me2 = ex.me()
		if me2 == nil or not me2.airborne then
			break
		end
		ex.wait(0.035)
	end
	ex.wait(hRange(0.07, 0.13))
	ex.face(0.2)
	ex.align()
	ex.skill("HuntersGrasp", 0.03, 0.07)
	ex.wait(hRange(0.3, 0.42))
	if ex.dead then
		return
	end
	ex.face(0.16)
	ex.align()
	ex.m1x(1, 0.2, 0.26, 0.05, 0.09)
	if ex.dead then
		return
	end
	local en = ex.enemy()
	local me = ex.me()
	if en ~= nil and me ~= nil and en.flatDist > 4.8 and ex.dashReady("Side") then
		local d = dirFlat(me.position, en.position + en.velocity * 0.12)
		if d ~= Vector3.zero then
			local right = Vector3.new(-d.Z, 0, d.X)
			local s = hChance(0.5) and 1 or -1
			ex.beginDash("Side", (d * 0.55 + right * s * 0.8).Unit)
			local dashAt = ex.now()
			while ex.now() - dashAt < 0.34 do
				if ex.dead then
					return
				end
				local e3 = ex.enemy()
				local m3 = ex.me()
				if e3 == nil or m3 == nil then
					break
				end
				if e3.flatDist <= 4.8 then
					break
				end
				local d3 = flat(e3.position + e3.velocity * 0.06 - m3.position)
				if d3.Magnitude > 0.05 then
					ex.setWorldDir(d3.Unit)
				end
				ex.wait(0.032)
			end
			ex.stopMove()
		end
	end
	ex.afterDashStrike()
	if ex.dead then
		return
	end
	ex.face(0.14)
	ex.align()
	local en3 = ex.enemy()
	if en3 ~= nil and en3.flatDist <= 9 and ex.slotReady("FlowingWater") then
		ex.skill("FlowingWater", 0.05, 0.09)
	elseif en3 ~= nil and en3.flatDist <= 7.5 then
		ex.m1x(2, 0.20, 0.28)
	end
end

local function runCounterPrey(ex)
	local en = ex.enemy()
	if en == nil then
		return
	end
	local hp0 = en.hpRatio
	ex.stopMove()
	ex.face(0.14)
	ex.skill("PreysPeril", 0.02, 0.05)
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
	ex.face(0.18)
	ex.align()
	local e2 = ex.enemy()
	local m2 = ex.me()
	if e2 ~= nil and m2 ~= nil and e2.flatDist > 6 and ex.dashReady("Side") then
		local d = dirFlat(m2.position, e2.position + e2.velocity * 0.08)
		if d ~= Vector3.zero then
			local right = Vector3.new(-d.Z, 0, d.X)
			local s = hChance(0.5) and 1 or -1
			ex.beginDash("Side", (d * 0.7 + right * s * 0.6).Unit)
			local dashAt = ex.now()
			while ex.now() - dashAt < 0.3 do
				if ex.dead then
					return
				end
				local e3 = ex.enemy()
				local m3 = ex.me()
				if e3 == nil or m3 == nil then
					break
				end
				if e3.flatDist <= 5 then
					break
				end
				local dd = flat(e3.position - m3.position)
				if dd.Magnitude > 0.05 then
					ex.setWorldDir(dd.Unit)
				end
				ex.wait(0.032)
			end
			ex.stopMove()
		end
	end
	ex.afterDashStrike()
end

local PLAN_DEFS = {
	{
		id = "guard_approach",
		name = "Guard Approach",
		role = "approach",
		maxRange = 999,
		guard = true,
		run = runApproach(true, 4.6, 1.35),
	},
	{
		id = "approach",
		name = "Approach",
		role = "approach",
		maxRange = 999,
		run = runApproach(false, 4.4, 1.15),
	},
	{
		id = "strafe_guard",
		name = "Strafe Guard",
		role = "spacing",
		minRange = 4.5,
		maxRange = 13.5,
		run = runStrafeGuard,
	},
	{
		id = "retreat_guard",
		name = "Retreat Reset",
		role = "retreat",
		maxRange = 11.5,
		run = runRetreatGuard,
	},
	{
		id = "bait_guard",
		name = "Wait / Bait",
		role = "bait",
		minRange = 5.0,
		maxRange = 16,
		run = runBaitGuard,
	},
	{
		id = "ker_dash",
		name = "Ker Dash",
		role = "dash",
		minRange = 6.2,
		maxRange = 16.5,
		dashSlots = { "Forward" },
		run = runKerDash,
	},
	{
		id = "hook_dash",
		name = "Hook Dash",
		role = "dash",
		minRange = 4.0,
		maxRange = 11.5,
		dashSlots = { "Side" },
		run = runHookDash,
	},
	{
		id = "side_evade",
		name = "Side Dash Evade",
		role = "evade",
		maxRange = 10.5,
		dashSlots = { "Side" },
		run = runSideEvade,
	},
	{
		id = "m1_chain_3",
		name = "M1 x3",
		role = "m1",
		maxRange = 7.5,
		run = runM1Chain3,
	},
	{
		id = "m1_four",
		name = "M1 x4 Knockback",
		role = "m1",
		maxRange = 7.5,
		run = runM1Four,
	},
	{
		id = "m1_3_1",
		name = "M1 x3 > Skill 1",
		role = "skill",
		maxRange = 7.5,
		skills = { "FlowingWater" },
		run = function(ex)
			runM1ThreeSkill(ex, "FlowingWater")
		end,
	},
	{
		id = "m1_2_2",
		name = "M1 x2 > Skill 2",
		role = "skill",
		maxRange = 7.2,
		skills = { "LethalWhirlwind" },
		run = runM1TwoSkill2,
	},
	{
		id = "m1_3_grasp",
		name = "M1 x3 > Skill 3",
		role = "skill",
		maxRange = 7.5,
		skills = { "HuntersGrasp" },
		run = function(ex)
			runM1ThreeSkill(ex, "HuntersGrasp")
		end,
	},
	{
		id = "uppercut_1",
		name = "Uppercut > Skill 1",
		role = "combo",
		maxRange = 6.8,
		skills = { "FlowingWater" },
		run = function(ex)
			runUppercutInto(ex, 0.22, 0.34, "FlowingWater")
		end,
	},
	{
		id = "uppercut_2",
		name = "Uppercut > Skill 2",
		role = "combo",
		maxRange = 6.8,
		skills = { "LethalWhirlwind" },
		run = function(ex)
			runUppercutInto(ex, 0.42, 0.55, "LethalWhirlwind")
		end,
	},
	{
		id = "upper_1_2",
		name = "Uppercut > 1 > SD > 2",
		role = "combo",
		maxRange = 6.8,
		skills = { "FlowingWater", "LethalWhirlwind" },
		run = runUppercut112,
	},
	{
		id = "downslam_3",
		name = "Downslam > 3 > Catch",
		role = "combo",
		maxRange = 7.2,
		skills = { "HuntersGrasp" },
		dashSlots = { "Side" },
		run = runDownslam3,
	},
	{
		id = "counter_prey",
		name = "Prey's Peril Counter",
		role = "counter",
		maxRange = 9.0,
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
	plan.needsSkills = #plan.skills > 0
	plan.needsCombos = plan.role == "combo"
	plan.cost = plan.cost or (6 + #plan.skills * 3 + #plan.dashSlots * 3)
	PLAN_BY_ID[plan.id] = plan
end

-- ---------------------------------------------------------------------------
-- Executor helpers exposed to plans
-- ---------------------------------------------------------------------------
local function newExecutor(token, entry)
	local ex = {
		token = token,
		entry = entry,
		dead = false,
	}

	function ex.check()
		if ex.token ~= state.gen then
			ex.dead = true
		end
		return not ex.dead
	end

	function ex.now()
		return nowFn()
	end

	function ex.wait(sec)
		if ex.dead then
			return
		end
		coroutine.yield(nowFn() + math.max(0.005, tonumber(sec) or 0.02))
		ex.check()
	end

	function ex.waitRange(a, b)
		ex.wait(hRange(a, b))
	end

	function ex.click(holdMin, holdMax, gapMin, gapMax)
		if ex.dead or not ex.check() then
			return
		end
		local hold = hHold(holdMin or 0.06, holdMax or 0.105)
		Input.click(hold)
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		ex.wait(hold + hRange(gapMin or 0.015, gapMax or 0.045))
	end

	-- Press-start to press-start spacing for M1 chains.
	function ex.m1x(count, gapMin, gapMax, lastMin, lastMax)
		for i = 1, count do
			if ex.dead or not ex.check() then
				return
			end
			local hold = hHold(0.055, 0.10)
			Input.click(hold)
			if ex.entry ~= nil then
				ex.entry.attempted = true
			end
			local gap
			if i == count then
				gap = hRange(lastMin or gapMin or 0.2, lastMax or gapMax or 0.28)
			else
				gap = hRange(gapMin or 0.2, gapMax or 0.28)
			end
			if hChance(mistakeChance()) then
				gap += hRange(0.04, 0.09)
			end
			ex.wait(math.max(hold + 0.015, gap))
		end
	end

	function ex.tapKey(code, holdMin, holdMax, afterMin, afterMax)
		if ex.dead or not ex.check() then
			return
		end
		local hold = hHold(holdMin or 0.06, holdMax or 0.10)
		Input.keyDown(code, hold + 0.3)
		ex.wait(hold)
		Input.keyUp(code)
		local after = hRange(afterMin or 0.025, afterMax or 0.06)
		if hChance(mistakeChance()) then
			after += hRange(0.03, 0.08)
		end
		ex.wait(after)
	end

	function ex.uppercut()
		if ex.dead or not ex.check() then
			return
		end
		Input.keyDown(SPACE, 0.6)
		ex.wait(hRange(0.03, 0.055))
		local hold = hHold(0.06, 0.10)
		Input.click(hold)
		if ex.entry ~= nil then
			ex.entry.attempted = true
		end
		ex.wait(hold + hRange(0.02, 0.05))
		Input.keyUp(SPACE)
	end

	function ex.skill(name, afterMin, afterMax)
		if ex.dead or not ex.check() then
			return
		end
		local code = SKILL_KEYS[name]
		if code == nil then
			return
		end
		markSkillUsed(name)
		ex.tapKey(code, 0.055, 0.095, afterMin or 0.03, afterMax or 0.07)
	end

	function ex.slotReady(name)
		return nowFn() >= (rt.skillReadyAt[name] or 0)
	end

	function ex.dashReady(slot)
		return nowFn() >= (rt.dashReadyAt[slot] or 0)
	end

	function ex.setKeys(keyList)
		if ex.dead then
			return
		end
		table.clear(desired)
		for _, code in ipairs(keyList) do
			desired[code] = true
		end
		applyIntent()
	end

	function ex.setWorldDir(worldDir, guard)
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

	function ex.guard(on)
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

	function ex.beginDash(slot, worldDir)
		if ex.dead or not ex.check() then
			return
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
		if ex.dead then
			return
		end
		markDashUsed(slot)
		ex.tapKey(Q, 0.065, 0.105, 0.015, 0.035)
	end

	function ex.face(duration)
		rt.faceUntil = math.max(rt.faceUntil, nowFn() + (duration or 0.15))
	end

	function ex.align()
		local en = sampleEnemy()
		local myChar = LocalPlayer.Character
		if en == nil or myChar == nil then
			return
		end
		pcall(World.rotateRootToward, myChar, en.position, 0.35)
	end

	function ex.me()
		return sampleMe()
	end

	function ex.enemy()
		return sampleEnemy()
	end

	function ex.afterDashStrike()
		if ex.dead then
			return
		end
		local en = ex.enemy()
		if en == nil or en.flatDist > 9.5 then
			return
		end
		ex.stopMove()
		ex.face(0.14)
		ex.align()
		if en.blocked and ex.slotReady("FlowingWater") and en.flatDist <= 11 then
			ex.skill("FlowingWater", 0.05, 0.09)
			return
		end
		ex.m1x(1, 0.19, 0.27, 0.15, 0.21)
		if ex.dead then
			return
		end
		en = ex.enemy()
		if en ~= nil and en.flatDist <= 7.6 then
			if en.blocked and ex.slotReady("FlowingWater") then
				ex.skill("FlowingWater", 0.04, 0.08)
			else
				ex.m1x(1, 0.20, 0.28)
			end
		end
	end

	return ex
end

-- ---------------------------------------------------------------------------
-- Reward attribution and learning
-- ---------------------------------------------------------------------------
local function entryActive(e, now)
	if e == nil then
		return false
	end
	if e.endedAt == nil then
		return true
	end
	return now - e.endedAt <= TAIL_WINDOW
end

local function creditDealt(dmg, now)
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if entryActive(e, now) and e.attempted then
			e.dealt += dmg
			return e
		end
	end
	return nil
end

local function creditTaken(dmg, now)
	for i = #rt.trail, 1, -1 do
		local e = rt.trail[i]
		if entryActive(e, now) then
			e.taken += dmg
			return e
		end
	end
	return nil
end

local function creditKill(now)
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

local function creditDeath(now)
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

local function ctxTotal(cxt)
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

local function banditUpdate(ctxKey, planId, reward)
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

local function settleEntry(e, now)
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

local function flushTrail(now)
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

local function finishEntry(now)
	local e = rt.activeEntry
	if e ~= nil and e.endedAt == nil then
		e.endedAt = now
	end
	rt.activeEntry = nil
end

local function noteCombat(now)
	if not rt.inFight then
		rt.inFight = true
		rt.winRecorded = false
		rt.lossRecorded = false
		stats.fights += 1
		dirty = true
	end
	rt.lastCombatAt = now
end

local function registerKill(now)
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
local function buildContext(me, target, enemies)
	local agg = math.clamp(tonumber(CONFIG.Fights.Aggression) or 0.55, 0, 1)
	local style = tostring(CONFIG.Fights.Style or "Normal")
	local now = nowFn()
	local hp = 1
	local myPos = nil
	local myVel = Vector3.zero
	if me ~= nil then
		hp = hpRatioOf(me)
		myPos = me.position
		myVel = me.velocity or Vector3.zero
	end
	local d = 999
	local stunned = false
	local blocking = false
	local dashing = false
	local enemyHp = 1
	local nearby = 0
	local behind = false
	local enemyAbove = 0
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
		agg = agg,
		style = style,
	}
	ctx.key = bucket
		.. (stunned and "S" or "-")
		.. (blocking and "B" or "-")
		.. hb
		.. (ctx.enemyLow and "L" or "-")
		.. (behind and "K" or "-")
		.. (pressure and "P" or "-")
	return ctx
end

local function planEligible(plan, ctx, now)
	local f = CONFIG.Fights
	if f == nil then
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

local function planBias(plan, c)
	local agg = c.agg
	local def = 1 - agg
	if c.style == "Aggressive" then
		agg = math.min(1.25, agg + 0.3)
		def = def * 0.65
	elseif c.style == "Defensive" then
		def = def + 0.35
		agg = agg * 0.7
	elseif c.style == "Adaptive" then
		if c.enemyLow or c.stunned then
			agg = agg + 0.3
		end
		if c.lowHp or c.crowd or c.enemyHpRatio > c.hpRatio + 0.25 then
			def = def + 0.35
		end
	end
	if c.lowHp then
		def = def + 0.5
	end
	if c.crowd then
		def = def + 0.35
	end
	if c.stunned then
		agg = agg + 0.2
	end
	if c.enemyLow then
		agg = agg + 0.2
	end
	local id = plan.id
	local close = c.bucket == "P"
	local midC = c.bucket == "C"
	local mid = c.bucket == "M"
	local far = c.bucket == "F"
	local b = 0
	if id == "guard_approach" then
		if far then
			b = 1.25 + 0.35 * agg
		elseif mid then
			b = 0.75 + 0.45 * agg
		elseif midC then
			b = 0.2 + 0.2 * agg
		else
			b = -1.1
		end
		if c.blocking then
			b += 0.2
		end
		if c.pressure then
			b += 0.25
		end
	elseif id == "approach" then
		if far then
			b = 1.3 + 0.35 * agg
		elseif mid then
			b = 0.8 + 0.45 * agg
		elseif midC then
			b = 0.2 + 0.2 * agg
		else
			b = -1.15
		end
		if c.blocking then
			b -= 0.12
		end
		if c.pressure then
			b -= 0.2
		end
	elseif id == "strafe_guard" then
		b = 0.12 + 0.35 * def
		if c.blocking then
			b += 0.3
		end
		if c.stunned then
			b -= 0.35
		end
		if c.pressure then
			b += 0.1
		end
	elseif id == "retreat_guard" then
		b = 0.15 + 0.7 * def
		if c.lowHp then
			b += 0.45
		end
		if c.crowd then
			b += 0.35
		end
		if c.enemyLow and not c.lowHp then
			b -= 0.25
		end
		if c.stunned then
			b -= 0.5
		end
		if not close then
			b -= 0.35
		end
	elseif id == "bait_guard" then
		b = 0.05 + 0.25 * def
		if c.blocking then
			b += 0.45
		end
		if c.pressure then
			b += 0.2
		end
		if c.stunned then
			b -= 0.6
		end
		if c.enemyLow then
			b -= 0.25
		end
	elseif id == "ker_dash" then
		b = 0.42 + 0.45 * agg
		if c.blocking then
			b += 0.5
		end
		if c.stunned then
			b -= 0.35
		end
		if c.enemyLow then
			b += 0.12
		end
		if close then
			b -= 0.2
		end
	elseif id == "hook_dash" then
		b = 0.32 + 0.42 * agg
		if c.blocking then
			b += 0.55
		end
		if c.pressure then
			b += 0.25
		end
		if c.stunned then
			b -= 0.3
		end
		if c.enemyLow then
			b += 0.15
		end
	elseif id == "side_evade" then
		b = 0.15 + 0.35 * def
		if c.pressure then
			b += 0.85
		end
		if c.dashing then
			b += 0.4
		end
		if c.lowHp then
			b += 0.3
		end
		if c.crowd then
			b += 0.2
		end
		if c.stunned then
			b -= 0.25
		end
	elseif id == "m1_chain_3" then
		b = 0.42 + 0.4 * agg
		if c.stunned then
			b += 0.15
		end
		if c.blocking then
			b -= 0.5
		end
		if c.enemyLow then
			b += 0.1
		end
	elseif id == "m1_four" then
		b = 0.32 + 0.35 * agg
		if c.enemyLow then
			b += 0.3
		end
		if c.stunned then
			b += 0.1
		end
		if c.blocking then
			b -= 0.55
		end
		if c.lowHp then
			b -= 0.1
		end
	elseif id == "m1_3_1" then
		b = 0.3 + 0.4 * agg
		if c.blocking then
			b += 0.45
		end
		if c.stunned then
			b += 0.2
		end
		if c.enemyLow then
			b += 0.15
		end
	elseif id == "m1_2_2" then
		b = 0.32 + 0.4 * agg
		if c.stunned then
			b += 0.35
		end
		if c.blocking then
			b -= 0.45
		end
		if c.enemyLow then
			b += 0.1
		end
	elseif id == "m1_3_grasp" then
		b = 0.28 + 0.38 * agg
		if c.stunned then
			b += 0.45
		end
		if c.blocking then
			b += 0.5
		end
		if c.enemyLow then
			b += 0.2
		end
		if c.enemyAbove > 3 then
			b -= 1.2
		end
	elseif id == "uppercut_1" then
		b = 0.42 + 0.45 * agg
		if c.stunned then
			b += 0.2
		end
		if c.blocking then
			b -= 0.45
		end
		if c.enemyAbove > 2 then
			b -= 1.0
		end
	elseif id == "uppercut_2" then
		b = 0.38 + 0.45 * agg
		if c.stunned then
			b += 0.2
		end
		if c.blocking then
			b -= 0.5
		end
		if c.enemyAbove > 2 then
			b -= 1.0
		end
	elseif id == "upper_1_2" then
		b = 0.34 + 0.4 * agg
		if c.stunned then
			b += 0.3
		end
		if c.blocking then
			b -= 0.5
		end
		if c.enemyAbove > 2 then
			b -= 1.0
		end
	elseif id == "downslam_3" then
		b = 0.46 + 0.45 * agg
		if c.blocking then
			b += 0.6
		end
		if c.stunned then
			b += 0.3
		end
		if c.enemyLow then
			b += 0.15
		end
		if c.enemyAbove > 2.5 then
			b -= 1.0
		end
	elseif id == "counter_prey" then
		b = 0.55
		if c.dashing then
			b += 0.35
		end
		if c.closing > 20 then
			b += 0.2
		end
		if c.lowHp then
			b += 0.15
		end
		if c.stunned then
			b -= 1.0
		end
	end
	return b
end

local function ucbScore(entry, totalN, c)
	local n = 0
	local mean = 0
	if type(entry) == "table" then
		n = tonumber(entry.n) or 0
		mean = tonumber(entry.mean) or 0
	end
	local logTerm = math.log(totalN + 1)
	if n <= 0 then
		return mean + c * math.sqrt(logTerm) + UNTRIED_BONUS
	end
	return mean + c * math.sqrt(logTerm / n)
end

local function selectPlan(ctx, now)
	local eligible = {}
	for _, plan in ipairs(PLANS) do
		if planEligible(plan, ctx, now) then
			eligible[#eligible + 1] = plan
		end
	end
	local count = #eligible
	if count == 0 then
		return nil
	end
	local exploration = tonumber(CONFIG.Brain.Exploration) or 0.06
	local c = math.clamp(exploration, 0, 3)
	local eps = math.clamp(exploration, 0, 1)
	if eps > 0 and hChance(eps) then
		local idx = math.floor(hRng() * count) + 1
		if idx < 1 then
			idx = 1
		elseif idx > count then
			idx = count
		end
		return eligible[idx]
	end
	local cxt = bandit.contexts[ctx.key]
	local totalN = ctxTotal(cxt)
	local bestPlan = nil
	local bestScore = -math.huge
	for i = 1, count do
		local plan = eligible[i]
		local entry = nil
		if type(cxt) == "table" then
			entry = cxt[plan.id]
		end
		local score = ucbScore(entry, totalN, c) + planBias(plan, ctx) + hRange(-0.01, 0.01)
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

local function resolveTargetInfo(preferStunned)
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

local function cancelPlan(now, releaseKeys)
	state.gen += 1
	rt.runner = nil
	rt.active = nil
	finishEntry(now)
	clearIntent(releaseKeys ~= false)
	rt.faceUntil = 0
end

local function decide(now)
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

local function launchPlan(plan, ctx, now)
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

local function resumeRunner(now)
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
local function perception(now)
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

local function ensureApm(limit)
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

local function onHeartbeat(dt)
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
						local cost = plan.cost
						local maxCost = math.max(1, limit / 8)
						if cost > maxCost then
							cost = maxCost
						end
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
local function legacyAimTick(step)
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
	if blockCfg ~= nil and blockCfg.Enabled == true and blockCfg.rotate ~= false then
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

local function aimTick(dt)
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
	local blockRotating = CONFIG.AutoBlock ~= nil and CONFIG.AutoBlock.Enabled == true and CONFIG.AutoBlock.rotate ~= false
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
local function fsFunction(name)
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

local function applyLoaded(decoded)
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

local function readSave(path)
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

function Brain.setEnabled(value)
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

function Brain.setTraining(value)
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

function Brain.setTargetMode(mode, key, label)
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
