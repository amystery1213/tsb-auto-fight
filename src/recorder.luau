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

local VALID_KEY_CODES = {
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

local PATTERN_IDS = {
	"uppercut_1", "uppercut_2", "upper_1_2", "downslam_3",
	"m1_3_1", "m1_2_2", "m1_3_grasp", "m1_chain_3", "m1_four",
	"ker_dash", "hook_dash", "side_evade", "counter_prey",
	"twisted_tech", "kyoto_tech", "kyoto_shiftlock", "reverse_kyoto_tech",
}

local FOCUS_CATEGORIES = {
	sideDashes = { "hook_dash", "side_evade" },
	dashes = { "ker_dash", "hook_dash" },
	combos = { "m1_chain_3", "m1_four", "m1_3_1", "m1_2_2", "m1_3_grasp" },
	twistedTech = { "twisted_tech" },
	kyotoTech = { "kyoto_tech", "kyoto_shiftlock" },
	reverseKyotoTech = { "reverse_kyoto_tech" },
	otherGarou = { "uppercut_1", "uppercut_2", "upper_1_2", "downslam_3", "counter_prey" },
}

local allowedByFocus: any

allowedByFocus = function(patternId: any): any
	if type(patternId) ~= "string" then
		return false
	end
	local brain = nil
	if CONFIG ~= nil then
		brain = CONFIG.Brain
	end
	if brain == nil or brain.LearnEverything ~= false then
		return true
	end
	local trainTypes = brain.TrainTypes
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

local maxEventsValue: any

maxEventsValue = function()
	local cfg = CONFIG.Recorder
	local n = cfg and tonumber(cfg.MaxEvents) or DEFAULT_MAX_EVENTS
	return math.clamp(math.floor(n), 64, 20000)
end

local minSamplesValue: any

minSamplesValue = function()
	local cfg = CONFIG.Recorder
	local n = cfg and tonumber(cfg.MinSamples) or DEFAULT_MIN_SAMPLES
	return math.clamp(math.floor(n), 1, 20)
end

local codeOf: any

codeOf = function(inputObject: any)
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

local guiCapturing: any

guiCapturing = function()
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

local canRecord: any

canRecord = function()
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

local syntheticBlocked: any

syntheticBlocked = function(now: any)
	local untilAt = 0
	if Input ~= nil then
		untilAt = tonumber(Input.syntheticUntil) or 0
	end
	return now < untilAt
end

local trimEvents: any

trimEvents = function()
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

local onBegan: any

onBegan = function(inputObject: any, gameProcessed: any)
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

local onEnded: any

onEnded = function(inputObject: any, gameProcessed: any)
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

local readSave: any

readSave = function()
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

local sanitizeLoaded: any

sanitizeLoaded = function(decoded: any)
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
	local shift = os.clock() - maxT - 0.25
	for _, item in ipairs(clean) do
		item.t += shift
	end
	events = clean
	active = {}
	return true
end

local median: any

median = function(values: any)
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

local newCounter: any

newCounter = function()
	local counts = {}
	local timings = {
		m1Gap = {},
		jumpToM1 = {},
		upperS1 = {},
		upperS2 = {},
		downslamS3 = {},
		twistedDashDelay = {},
		kyotoCancel = {},
		reverseKyotoWait = {},
	}
	return counts, timings
end

local nextEventAfter: any

nextEventAfter = function(source: any, startIndex: any, accepted: any, maxGap: any)
	for i = startIndex + 1, #source do
		local item = source[i]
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

local nextEventOfKey: any

nextEventOfKey = function(source: any, startIndex: any, key: any, maxGap: any)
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

local heldAt: any

heldAt = function(source: any, key: any, at: any, window: any)
	local lookback = window or 0.7
	for i = #source, 1, -1 do
		local item = source[i]
		if item.t > at + 0.03 then
			continue
		end
		if item.t < at - lookback then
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

local HELD_WINDOW = 5.1

local directionHeld: any

directionHeld = function(source: any, at: any): any
	return heldAt(source, "W", at, HELD_WINDOW) or heldAt(source, "A", at, HELD_WINDOW) or heldAt(source, "S", at, HELD_WINDOW) or heldAt(source, "D", at, HELD_WINDOW)
end

local sideOrBackHeld: any

sideOrBackHeld = function(source: any, at: any): any
	return heldAt(source, "A", at, HELD_WINDOW) or heldAt(source, "S", at, HELD_WINDOW) or heldAt(source, "D", at, HELD_WINDOW)
end

local firstEventInWindow: any

firstEventInWindow = function(source: any, key: any, minT: any, maxT: any): any
	for _, item in ipairs(source) do
		if item.k == key and item.t >= minT and item.t <= maxT then
			return item
		end
	end
	return nil
end

local spacePressFor: any

spacePressFor = function(source: any, m1Event: any)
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

local analyze: any

analyze = function()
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
	for runIndex, run in ipairs(runs) do
		if #run >= 4 then
			local m4 = run[4]
			local nextRun = runs[runIndex + 1]
			local limit = nextRun ~= nil and nextRun[1].t or math.huge
			local chosenQ = nil
			for _, item in ipairs(events) do
				if item.k == "Q" and item.t >= m4.t + 0.02 and item.t <= math.min(m4.t + 0.55, limit) then
					if heldAt(events, "W", item.t, HELD_WINDOW) or not directionHeld(events, item.t) then
						if chosenQ == nil or item.t < chosenQ.t then
							chosenQ = item
						end
					end
				end
			end
			if chosenQ ~= nil then
				counts.twisted_tech = (counts.twisted_tech or 0) + 1
				timings.twistedDashDelay[#timings.twistedDashDelay + 1] = chosenQ.t - m4.t
			end
		end
	end
	for runIndex, run in ipairs(runs) do
		if #run >= 3 then
			local nextRun = runs[runIndex + 1]
			local limit = math.huge
			if nextRun ~= nil then
				limit = nextRun[1].t
			end
			local lastHit = run[#run]
			local one = firstEventInWindow(events, "1", lastHit.t - 0.02, math.min(lastHit.t + 1.15, limit))
			if one ~= nil then
				local two = firstEventInWindow(events, "2", one.t + 0.35, math.min(one.t + 2.9, limit))
				if two ~= nil then
					local techQ = nil
					local techDist = nil
					local shiftQ = nil
					local shiftDist = nil
					for _, item in ipairs(events) do
						if item.k == "Q" then
							if item.t >= one.t + 0.25 and item.t <= math.min(two.t + 0.25, limit) and sideOrBackHeld(events, item.t) then
								local dist = math.abs(item.t - two.t)
								if techDist == nil or dist < techDist then
									techQ = item
									techDist = dist
								end
							end
							if item.t >= one.t and item.t <= limit and math.abs(item.t - two.t) <= 0.22 and not directionHeld(events, item.t) then
								local dist = math.abs(item.t - two.t)
								if shiftDist == nil or dist < shiftDist then
									shiftQ = item
									shiftDist = dist
								end
							end
						end
					end
					if techQ ~= nil then
						counts.kyoto_tech = (counts.kyoto_tech or 0) + 1
						timings.kyotoCancel[#timings.kyotoCancel + 1] = two.t - one.t
					end
					if shiftQ ~= nil then
						counts.kyoto_shiftlock = (counts.kyoto_shiftlock or 0) + 1
					end
				end
			end
			local two = firstEventInWindow(events, "2", lastHit.t - 0.02, math.min(lastHit.t + 1.15, limit))
			if two ~= nil then
				local reverseOne = firstEventInWindow(events, "1", two.t + 0.4, math.min(two.t + 2.9, limit))
				if reverseOne ~= nil then
					counts.reverse_kyoto_tech = (counts.reverse_kyoto_tech or 0) + 1
					timings.reverseKyotoWait[#timings.reverseKyotoWait + 1] = reverseOne.t - two.t
				end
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
		end
		if item.k == "4" then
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
	if not allowedByFocus(planId) then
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
		if allowedByFocus(id) then
			local count = tonumber(result.counts[id]) or 0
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
	Recorder.save()
	return true
end

Recorder.reset = Recorder.clear

function Recorder.getStats()
	local result = analyze()
	local minSamples = minSamplesValue()
	local patternCount = 0
	local sampleCount = 0
	for _, id in ipairs(PATTERN_IDS) do
		if allowedByFocus(id) then
			local count = tonumber(result.counts[id]) or 0
			if count >= minSamples then
				patternCount += 1
			end
			sampleCount += count
		end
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

function Recorder.getEvents()
	local out = {}
	for index, item in ipairs(events) do
		out[index] = { t = item.t, k = item.k, hold = item.hold }
	end
	return out
end

function Recorder.exportReplay()
	local out = {}
	local firstT = #events > 0 and events[1].t or 0
	local duration = 0
	for index, item in ipairs(events) do
		local t = math.max(0, item.t - firstT)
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
	local raw = decoded.events
	if type(raw) ~= "table" or #raw == 0 then
		return false, "Replay has no events."
	end
	local cleanRaw = {}
	local maxCount = maxEventsValue()
	local startIndex = 1
	if #raw > maxCount then
		startIndex = #raw - maxCount + 1
	end
	for index = startIndex, #raw do
		local item = raw[index]
		if type(item) ~= "table" then
			return false, "Replay has invalid events."
		end
		local t = tonumber(item.t)
		local k = item.k
		local hold = tonumber(item.hold) or 0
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
	local ok = sanitizeLoaded({ version = SAVE_VERSION, events = cleanRaw })
	if not ok then
		return false, "Replay could not be loaded."
	end
	minedDirty = true
	dirty = true
	pcall(Recorder.save)
	return true, string.format("Imported %d replay events.", #events)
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
