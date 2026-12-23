-- Brain: contextual UCB1 fight planner and executor
local Brain = {}

Brain.onUpdate = nil

local Humanizer = SSF.Humanize
local World = SSF.World
local Input = SSF.Input

local SAVE_PATH = "SigmaAndSkibidiFights/brain_v1.json"
local FOLDER = "SigmaAndSkibidiFights"
local DECISION_INTERVAL = 1 / 15
local UPDATE_INTERVAL = 0.52
local UNTRIED_BONUS = 0.35

local STEP_KEYS = {
	One = Enum.KeyCode.One,
	Two = Enum.KeyCode.Two,
	Three = Enum.KeyCode.Three,
	Four = Enum.KeyCode.Four,
	R = Enum.KeyCode.R,
	Space = Enum.KeyCode.Space,
}

local MOVE_KEYS = {
	W = Enum.KeyCode.W,
	A = Enum.KeyCode.A,
	S = Enum.KeyCode.S,
	D = Enum.KeyCode.D,
}

local DASH_KEYS = {
	forward = Enum.KeyCode.W,
	back = Enum.KeyCode.S,
	left = Enum.KeyCode.A,
	right = Enum.KeyCode.D,
}

local PLANS = {
	{
		id = "approach",
		name = "Approach",
		role = "approach",
		maxRange = 999,
		steps = {
			{ kind = "move", key = "W", duration = 0.42 },
			{ kind = "wait", min = 0.03, max = 0.08 },
		},
	},
	{
		id = "retreat",
		name = "Retreat / Kite",
		role = "retreat",
		maxRange = 999,
		steps = {
			{ kind = "move", key = "S", duration = 0.38 },
			{ kind = "wait", min = 0.04, max = 0.1 },
		},
	},
	{
		id = "strafe",
		name = "Strafe Spacing",
		role = "spacing",
		maxRange = 999,
		steps = {
			{ kind = "move", key = "D", duration = 0.24 },
			{ kind = "move", key = "A", duration = 0.22 },
			{ kind = "wait", min = 0.03, max = 0.07 },
		},
	},
	{
		id = "dash_engage",
		name = "Forward Dash Engage",
		role = "dash_engage",
		maxRange = 45,
		steps = {
			{ kind = "dash", dir = "forward" },
			{ kind = "click", count = 2, gapMin = 0.16, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
		},
	},
	{
		id = "side_evade",
		name = "Side Dash Evade",
		role = "evade",
		maxRange = 22,
		steps = {
			{ kind = "dash", dir = "left" },
			{ kind = "wait", min = 0.06, max = 0.12 },
			{ kind = "move", key = "D", duration = 0.16 },
		},
	},
	{
		id = "m1_chain",
		name = "M1 Chain",
		role = "m1",
		maxRange = 12,
		steps = {
			{ kind = "click", count = 4, gapMin = 0.15, gapMax = 0.24, holdMin = 0.07, holdMax = 0.13 },
		},
	},
	{
		id = "m1_triple",
		name = "M1 Triple",
		role = "m1",
		maxRange = 12,
		steps = {
			{ kind = "click", count = 3, gapMin = 0.15, gapMax = 0.24, holdMin = 0.07, holdMax = 0.13 },
		},
	},
	{
		id = "m1_skill1",
		name = "M1 + Skill 1 Confirm",
		role = "skill",
		maxRange = 15,
		steps = {
			{ kind = "click", count = 2, gapMin = 0.16, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
			{ kind = "key", key = "One", holdMin = 0.05, holdMax = 0.1, delayMin = 0.06, delayMax = 0.14 },
			{ kind = "click", count = 1, gapMin = 0.15, gapMax = 0.2, holdMin = 0.08, holdMax = 0.12 },
		},
	},
	{
		id = "skill_open",
		name = "Skill Opener + M1 Chase",
		role = "skill",
		maxRange = 18,
		steps = {
			{ kind = "key", key = "Two", holdMin = 0.05, holdMax = 0.1, delayMin = 0.03, delayMax = 0.08 },
			{ kind = "move", key = "W", duration = 0.2 },
			{ kind = "click", count = 3, gapMin = 0.15, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
		},
	},
	{
		id = "full_combo",
		name = "Full Combo",
		role = "combo",
		maxRange = 11,
		steps = {
			{ kind = "click", count = 3, gapMin = 0.15, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
			{ kind = "key", key = "One", holdMin = 0.05, holdMax = 0.1, delayMin = 0.06, delayMax = 0.12 },
			{ kind = "click", count = 2, gapMin = 0.16, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
			{ kind = "key", key = "Two", holdMin = 0.05, holdMax = 0.1, delayMin = 0.06, delayMax = 0.12 },
			{ kind = "dash", dir = "forward" },
			{ kind = "click", count = 1, gapMin = 0.15, gapMax = 0.2, holdMin = 0.08, holdMax = 0.12 },
		},
	},
	{
		id = "ultimate",
		name = "Ultimate (R)",
		role = "ult",
		maxRange = 14,
		steps = {
			{ kind = "key", key = "R", holdMin = 0.08, holdMax = 0.14, delayMin = 0.04, delayMax = 0.1 },
			{ kind = "wait", min = 0.08, max = 0.16 },
			{ kind = "click", count = 1, gapMin = 0.15, gapMax = 0.2, holdMin = 0.08, holdMax = 0.12 },
		},
	},
	{
		id = "punish_stun",
		name = "Punish Stunned Burst",
		role = "punish",
		maxRange = 12,
		steps = {
			{ kind = "move", key = "W", duration = 0.12 },
			{ kind = "click", count = 3, gapMin = 0.15, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
			{ kind = "key", key = "One", holdMin = 0.05, holdMax = 0.1, delayMin = 0.05, delayMax = 0.12 },
		},
	},
	{
		id = "tech_dash_cancel",
		name = "Tech Dash Cancel",
		role = "tech",
		maxRange = 12,
		steps = {
			{ kind = "dash", dir = "forward" },
			{ kind = "wait", min = 0.03, max = 0.07 },
			{ kind = "click", count = 2, gapMin = 0.15, gapMax = 0.2, holdMin = 0.08, holdMax = 0.11 },
		},
	},
	{
		id = "tech_side_cancel",
		name = "Tech Side-Dash Cancel",
		role = "tech",
		maxRange = 12,
		steps = {
			{ kind = "dash", dir = "left" },
			{ kind = "wait", min = 0.03, max = 0.07 },
			{ kind = "move", key = "W", duration = 0.12 },
			{ kind = "click", count = 2, gapMin = 0.15, gapMax = 0.2, holdMin = 0.08, holdMax = 0.11 },
		},
	},
	{
		id = "tech_block_jump",
		name = "Tech Jump Cancel",
		role = "tech",
		maxRange = 12,
		steps = {
			{ kind = "key", key = "Space", holdMin = 0.05, holdMax = 0.09, delayMin = 0.02, delayMax = 0.05 },
			{ kind = "wait", min = 0.06, max = 0.12 },
			{ kind = "click", count = 2, gapMin = 0.16, gapMax = 0.22, holdMin = 0.08, holdMax = 0.12 },
		},
	},
	{
		id = "wait_bait",
		name = "Wait / Bait",
		role = "bait",
		maxRange = 999,
		steps = {
			{ kind = "wait", min = 0.35, max = 0.65 },
			{ kind = "move", key = "S", duration = 0.1 },
		},
	},
}

local PLAN_BY_ID = {}

for _, plan in ipairs(PLANS) do
	local cost = 0
	local needsSkills = false
	local needsForwardDash = false
	local needsSideDash = false
	for _, step in ipairs(plan.steps) do
		local kind = step.kind
		if kind == "click" then
			cost += (step.count or 1)
		elseif kind == "key" then
			cost += 1
			local key = step.key
			if key == "One" or key == "Two" or key == "Three" or key == "Four" or key == "R" then
				needsSkills = true
			end
		elseif kind == "move" then
			cost += 1
		elseif kind == "dash" then
			cost += 2
			if step.dir == "left" or step.dir == "right" then
				needsSideDash = true
			else
				needsForwardDash = true
			end
		end
	end
	plan.cost = math.max(1, cost)
	plan.needsSkills = needsSkills
	plan.needsCombos = plan.role == "combo"
	plan.needsTechs = plan.role == "tech"
	plan.needsForwardDash = needsForwardDash
	plan.needsSideDash = needsSideDash
	plan.usesDashCooldown = needsForwardDash or needsSideDash
	plan.usesSkillCooldown = needsSkills
	PLAN_BY_ID[plan.id] = plan
end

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
	dashReadyAt = 0,
	skillReadyAt = 0,
	decideAcc = 0,
	uiAcc = 0,
	nextDecisionAt = 0,
	creditPlanId = nil,
	creditCtx = nil,
	pendingDealt = 0,
	pendingTaken = 0,
	pendingKills = 0,
	pendingDeaths = 0,
	inFight = false,
	winRecorded = false,
	lossRecorded = false,
	lastCombatAt = 0,
	lastSelfHealth = nil,
	wasAlive = false,
	sessionActive = false,
	tracked = {},
	enemies = {},
	lastTargetName = "none",
	lockCharacter = nil,
	stickyCharacter = nil,
	targetSignature = "",
}

local function resetSession()
	rt.tracked = {}
	rt.enemies = {}
	rt.inFight = false
	rt.winRecorded = false
	rt.lossRecorded = false
	rt.lastCombatAt = 0
	rt.lastSelfHealth = nil
	rt.wasAlive = false
	rt.lastTargetName = "none"
	rt.lockCharacter = nil
	rt.stickyCharacter = nil
	rt.targetSignature = ""
	rt.dashReadyAt = 0
	rt.skillReadyAt = 0
	rt.decideAcc = 0
	rt.nextDecisionAt = 0
	rt.sessionActive = false
	rt.pendingDealt = 0
	rt.pendingTaken = 0
	rt.pendingKills = 0
	rt.pendingDeaths = 0
	rt.creditCtx = nil
	rt.creditPlanId = nil
end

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
		version = 1,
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
			if contextCount >= 128 then
				break
			end
			if type(key) == "string" and #key > 0 and #key <= 32 and type(plans) == "table" then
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
							if n > 0 then
								clean[planId] = { n = n, mean = mean }
								any = true
							end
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
	for _, field in ipairs({"fights", "wins", "losses", "kills", "deaths", "rewardCount"}) do
		local v = newStats[field]
		if v < 0 then
			v = 0
		end
		newStats[field] = math.floor(v)
	end
	for _, field in ipairs({"damageDealt", "damageTaken", "updatedAt"}) do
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
	local cxt = bandit.contexts[ctxKey]
	if type(cxt) ~= "table" then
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

local function creditReward(now, force)
	local dealt = rt.pendingDealt
	local taken = rt.pendingTaken
	local kills = rt.pendingKills
	local deaths = rt.pendingDeaths
	local activity = dealt > 0 or taken > 0 or kills > 0 or deaths > 0
	if not activity and not force then
		return
	end
	if rt.creditPlanId == nil and not activity then
		return
	end
	rt.pendingDealt = 0
	rt.pendingTaken = 0
	rt.pendingKills = 0
	rt.pendingDeaths = 0
	if not state.training then
		return
	end
	local reward = dealt / 25 - 0.7 * taken / 25 + 4 * kills - 3 * deaths
	stats.totalReward += reward
	stats.rewardCount += 1
	stats.avgReward = stats.totalReward / stats.rewardCount
	stats.lastReward = reward
	stats.updatedAt = os.time()
	if rt.creditPlanId ~= nil and rt.creditCtx ~= nil then
		banditUpdate(rt.creditCtx, rt.creditPlanId, reward)
	end
	dirty = true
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
	rt.pendingKills += 1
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

local function cancelPlan(now, releaseKeys)
	state.gen += 1
	rt.runner = nil
	rt.active = nil
	creditReward(now, false)
	rt.creditCtx = nil
	rt.creditPlanId = nil
	if releaseKeys ~= false then
		pcall(Input.stop)
	end
end

local function pause(sec)
	sec = tonumber(sec) or 0.05
	if sec < 0.005 then
		sec = 0.005
	end
	coroutine.yield(nowFn() + sec)
end

local function mistakeChance()
	if not humanizeOn() then
		return 0
	end
	local exploration = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.08, 0, 1)
	return math.clamp(0.008 + exploration * 0.12, 0, 0.15)
end

local function executePlan(plan, token)
	for _, step in ipairs(plan.steps) do
		if token ~= state.gen then
			return false
		end
		local slip = hChance(mistakeChance())
		local kind = step.kind
		if kind == "click" then
			local count = step.count or 1
			if count < 1 then
				count = 1
			end
			for i = 1, count do
				if token ~= state.gen then
					return false
				end
				local hold = hHold(step.holdMin or 0.07, step.holdMax or 0.13)
				if slip and i == 1 then
					hold = math.max(0.02, hold * hRange(0.45, 0.7))
				end
				Input.click(hold)
				if i < count then
					local gap = hRange(step.gapMin or 0.15, step.gapMax or 0.24)
					if slip then
						gap = gap * hRange(1.25, 1.6)
					end
					pause(hold + gap)
				else
					pause(hold + hRange(0.02, 0.06))
				end
				if token ~= state.gen then
					return false
				end
			end
		elseif kind == "key" then
			local code = STEP_KEYS[step.key]
			if code ~= nil then
				local delay = hRange(step.delayMin or 0.02, step.delayMax or 0.08)
				if slip then
					delay += hRange(0.04, 0.12)
				end
				pause(delay)
				if token ~= state.gen then
					return false
				end
				local hold = hHold(step.holdMin or 0.05, step.holdMax or 0.1)
				if slip then
					hold = math.max(0.02, hold * hRange(0.45, 0.7))
				end
				Input.keyDown(code, hold + 0.25)
				pause(hold)
				Input.keyUp(code)
				if token ~= state.gen then
					return false
				end
				pause(hRange(0.02, 0.05))
				if token ~= state.gen then
					return false
				end
			end
		elseif kind == "move" then
			local code = MOVE_KEYS[step.key]
			if code ~= nil then
				local base = tonumber(step.duration) or 0.25
				local dur = hRange(base * 0.85, base * 1.15)
				if slip then
					dur = math.max(0.05, dur * hRange(0.55, 0.8))
				end
				Input.keyDown(code, dur + 0.3)
				pause(dur)
				Input.keyUp(code)
				if token ~= state.gen then
					return false
				end
				pause(hRange(0.015, 0.04))
				if token ~= state.gen then
					return false
				end
			end
		elseif kind == "dash" then
			if slip then
				pause(hRange(0.08, 0.18))
				if token ~= state.gen then
					return false
				end
			end
			local code = nil
			if step.dir ~= nil then
				code = DASH_KEYS[step.dir]
			end
			Input.dash(code)
			pause(hRange(0.05, 0.1))
			if token ~= state.gen then
				return false
			end
		elseif kind == "wait" then
			local wait = hRange(step.min or 0.1, step.max or 0.3)
			if slip then
				wait += hRange(0.08, 0.2)
			end
			pause(wait)
			if token ~= state.gen then
				return false
			end
		end
	end
	return true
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
		creditReward(now, true)
		rt.creditCtx = nil
		rt.creditPlanId = nil
		rt.nextDecisionAt = now + hRange(0.03, 0.09)
	else
		r.wakeAt = tonumber(wakeAt) or now
	end
end

local function hpRatioOf(info)
	local ratio = tonumber(info.hpRatio)
	if ratio == nil then
		local hp = tonumber(info.health) or 0
		local mx = tonumber(info.maxHealth) or 0
		if mx > 0 then
			ratio = hp / mx
		else
			ratio = 0
		end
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

local function distBucket(d)
	if d > 18 then
		return "F"
	elseif d >= 9 then
		return "M"
	end
	return "C"
end

local function hpBucket(ratio)
	if ratio < 0.35 then
		return "L"
	elseif ratio < 0.7 then
		return "M"
	end
	return "H"
end

local function buildContext(me, target, enemies)
	local agg = math.clamp(tonumber(CONFIG.Fights.Aggression) or 0.55, 0, 1)
	local style = tostring(CONFIG.Fights.Style or "Normal")
	local hp = 1
	if me ~= nil then
		hp = hpRatioOf(me)
	end
	local d = 10
	local stunned = false
	local blocking = false
	local dashing = false
	local enemyHp = 1
	local nearby = 0
	if target ~= nil then
		d = targetDistance(target)
		stunned = target.stunned == true
		blocking = target.blocking == true
		dashing = target.dashing == true
		enemyHp = hpRatioOf(target)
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
		hpRatio = hp,
		hpBucket = hb,
		enemyHpRatio = enemyHp,
		enemyLow = enemyHp < 0.35,
		lowHp = hp < 0.35,
		crowd = nearby >= 1,
		nearby = nearby,
		agg = agg,
		style = style,
	}
	ctx.key = bucket .. (stunned and "1" or "0") .. (blocking and "1" or "0") .. hb
	return ctx
end

local function planEligible(plan, now)
	local f = CONFIG.Fights
	if plan.needsCombos and not f.UseCombos then
		return false
	end
	if plan.needsTechs and not f.UseTechs then
		return false
	end
	if plan.needsSkills and not f.UseSkills then
		return false
	end
	if plan.needsForwardDash and not f.UseDashes then
		return false
	end
	if plan.needsSideDash and not f.UseSideDashes then
		return false
	end
	if plan.usesDashCooldown and now < rt.dashReadyAt then
		return false
	end
	if plan.usesSkillCooldown and now < rt.skillReadyAt then
		return false
	end
	return true
end

local function planRangeEligible(plan, ctx)
	if ctx.bucket == "F" and plan.role ~= "approach" and plan.role ~= "dash_engage" then
		return false
	end
	return ctx.distance <= plan.maxRange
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

local function planBias(plan, c)
	local agg = c.agg
	local def = 1 - agg
	local style = c.style
	if style == "Aggressive" then
		agg = math.min(1.25, agg + 0.3)
		def = def * 0.65
	elseif style == "Defensive" then
		def = def + 0.35
		agg = agg * 0.7
	elseif style == "Adaptive" then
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
	local far = c.bucket == "F"
	local mid = c.bucket == "M"
	local close = c.bucket == "C"
	local role = plan.role
	local b = 0
	if role == "approach" then
		if far then
			b = 0.35 + 0.9 * agg
		elseif mid then
			b = 0.1 + 0.5 * agg
		else
			b = -0.3
		end
	elseif role == "retreat" then
		b = 0.85 * def - 0.3
		if far then
			b = b - 0.25
		end
		if c.enemyLow and not c.lowHp then
			b = b - 0.25
		end
		if c.crowd then
			b = b + 0.25
		end
	elseif role == "spacing" then
		b = 0.1 + 0.4 * def
		if far then
			b = b - 0.2
		end
		if close then
			b = b + 0.15 * def
		end
		if c.blocking then
			b = b + 0.15
		end
	elseif role == "dash_engage" then
		if far then
			b = 0.8 * agg
		elseif mid then
			b = 0.65 * agg
		else
			b = 0.15 * agg
		end
		if c.stunned then
			b = b + 0.2
		end
	elseif role == "evade" then
		b = 0.1 + 0.3 * def
		if close then
			b = b + 0.2
		end
		if far then
			b = b - 0.35
		end
		if c.crowd then
			b = b + 0.35
		end
		if c.blocking then
			b = b + 0.2
		end
		if c.dashing then
			b = b + 0.4
		end
	elseif role == "m1" then
		if close then
			b = 0.3 + 0.45 * agg
		elseif mid then
			b = -0.35 + 0.15 * agg
		else
			b = -1.2
		end
		if c.blocking then
			b = b - 0.3
		end
		if c.stunned then
			b = b + 0.25
		end
	elseif role == "skill" then
		if close then
			b = 0.35 + 0.4 * agg
		elseif mid then
			b = 0.25 + 0.35 * agg
		else
			b = -0.6
		end
		if c.blocking then
			b = b + 0.1
		end
		if c.stunned then
			b = b + 0.25
		end
	elseif role == "combo" then
		b = 0.5 + 0.55 * agg
		if c.stunned then
			b = b + 0.55
		end
		if c.blocking then
			b = b - 0.2
		end
		if c.enemyLow then
			b = b + 0.2
		end
		if c.lowHp then
			b = b - 0.15
		end
	elseif role == "ult" then
		b = 0.15 + 0.25 * agg
		if c.stunned then
			b = b + 1.0
		end
		if c.enemyLow then
			b = b + 0.85
		end
		if c.blocking then
			b = b - 0.1
		end
	elseif role == "punish" then
		b = 0.15 + 0.4 * agg
		if c.stunned then
			b = b + 1.1
		end
		if c.blocking then
			b = b - 0.1
		end
	elseif role == "tech" then
		if plan.id == "tech_dash_cancel" then
			b = 0.15 + 0.3 * agg
			if c.stunned then
				b = b + 0.25
			end
			if c.blocking then
				b = b + 0.1
			end
		elseif plan.id == "tech_side_cancel" then
			b = 0.1 + 0.3 * def
			if c.crowd then
				b = b + 0.3
			end
			if c.blocking then
				b = b + 0.15
			end
			if c.dashing then
				b = b + 0.35
			end
		else
			b = 0.1 + 0.25 * def
			if c.blocking then
				b = b + 0.3
			end
			if c.stunned then
				b = b - 0.2
			end
			if c.enemyLow then
				b = b - 0.1
			end
		end
	elseif role == "bait" then
		b = 0.05 + 0.15 * def
		if c.blocking then
			b = b + 0.45
		end
		if far then
			b = b + 0.15 * def
		end
		if c.lowHp then
			b = b + 0.25
		end
		if c.enemyLow then
			b = b - 0.2
		end
		if c.stunned then
			b = b - 0.5
		end
	end
	return b
end

local function selectPlan(ctx, now)
	local eligible = {}
	for _, plan in ipairs(PLANS) do
		if planEligible(plan, now) and planRangeEligible(plan, ctx) then
			eligible[#eligible + 1] = plan
		end
	end
	if #eligible == 0 then
		for _, plan in ipairs(PLANS) do
			if planEligible(plan, now) and planRangeEligible(plan, ctx) then
				eligible[#eligible + 1] = plan
			end
		end
	end
	local count = #eligible
	if count == 0 then
		return nil
	end
	local exploration = tonumber(CONFIG.Brain.Exploration) or 0.08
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
	rt.creditCtx = ctx.key
	rt.creditPlanId = plan.id
	if plan.usesDashCooldown then
		rt.dashReadyAt = now + math.max(0, tonumber(CONFIG.Fights.DashCooldown) or 3)
	end
	if plan.usesSkillCooldown then
		rt.skillReadyAt = now + math.max(0, tonumber(CONFIG.Fights.SkillCooldown) or 4)
	end
	local co = coroutine.create(function()
		return executePlan(plan, token)
	end)
	rt.runner = { co = co, token = token, wakeAt = now }
	dirty = true
end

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
			rt.pendingTaken += dmg
			dirty = true
			noteCombat(now)
		end
		rt.lastSelfHealth = hp
		rt.wasAlive = true
	else
		if rt.wasAlive then
			stats.deaths += 1
			rt.pendingDeaths += 1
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
							rt.pendingDealt += rec.health
							registerKill(now)
						end
						rt.tracked[ch] = nil
					else
						if ehp < rec.health - 0.001 then
							local dmg = rec.health - ehp
							stats.damageDealt += dmg
							rt.pendingDealt += dmg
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
				rt.pendingDealt += rec.health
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
	local limit = tonumber(brainCfg.APMLimit) or 260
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
		if rt.sessionActive or rt.runner ~= nil or rt.active ~= nil then
			cancelPlan(now, true)
			resetSession()
			if dirty then
				Brain.save()
			end
		end
		rt.decideAcc = 0
	else
		rt.sessionActive = true
		perception(now)
		local r = rt.runner
		if r ~= nil then
			if r.token ~= state.gen then
				rt.runner = nil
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
						local limit = tonumber(CONFIG.Brain.APMLimit) or 260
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

local function aimTick(dt)
	if not state.started then
		return
	end
	local fightCfg = CONFIG.Fights
	if fightCfg == nil or fightCfg.Enabled ~= true then
		return
	end
	if fightCfg.AutoAim == false then
		return
	end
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
	local step = tonumber(dt) or 0.016
	if step < 0.004 then
		step = 0.004
	elseif step > 0.05 then
		step = 0.05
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

function Brain.start()
	if state.started then
		return
	end
	state.started = true
	resetSession()
	if CONFIG.Brain.Training ~= nil then
		state.training = CONFIG.Brain.Training == true
	end
	ensureApm(tonumber(CONFIG.Brain.APMLimit) or 260)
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
	local readFn = fsFunction("readfile")
	if readFn == nil then
		return false
	end
	local isFn = fsFunction("isfile")
	if isFn ~= nil then
		local okExists, exists = pcall(isFn, SAVE_PATH)
		if not okExists or exists ~= true then
			return false
		end
	end
	local okRead, raw = pcall(readFn, SAVE_PATH)
	if not okRead or type(raw) ~= "string" or #raw == 0 then
		return false
	end
	local okDec, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	if not okDec then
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
	local c = math.clamp(tonumber(CONFIG.Brain.Exploration) or 0.08, 0, 3)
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
			eligible = planEligible(plan, now) and planRangeEligible(plan, ctx),
		}
	end
	return out
end

SSF.Brain = Brain
