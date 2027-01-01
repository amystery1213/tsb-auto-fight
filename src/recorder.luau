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
