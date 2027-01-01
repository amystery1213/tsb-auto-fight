-- Extras: persistent preferences, brain sharing, adaptation, practice, exports, recovery, keybind checks
local Extras: any = {}

local httpService: any = SSF.Services.HttpService
local runService: any = SSF.Services.RunService
local teleportService: any = SSF.Services.TeleportService
local World: any = SSF.World
local Input: any = SSF.Input
local Brain: any = SSF.Brain
local Recorder: any = SSF.Recorder
local AutoBlock: any = SSF.AutoBlock
local player: any = SSF.LocalPlayer

local FOLDER: any = "SigmaAndSkibidiFights"
local CONFIG_PATH: any = FOLDER .. "/config_v1.json"
local ADAPT_PATH: any = FOLDER .. "/adapt_v1.json"
local SHARE_PATH: any = FOLDER .. "/brain_shared_v1.json"
local REPLAY_PATH: any = FOLDER .. "/replay_v1.json"
local TELEMETRY_PATH: any = FOLDER .. "/telemetry_v1.json"
local MAX_ADAPT_PROFILES: any = 24
local CONFIG_VERSION: any = 3
local LEGACY_TIMING_FIELDS: any = {
	AutoBlock = {
		"ReactionMin", "ReactionMax", "SlowChance", "SlowExtraMax",
		"MissChance", "HoldJitter", "CounterDelayMin", "CounterDelayMax",
	},
	Brain = { "APMLimit" },
}

local PRACTICE_LIST: any = {
	{ id = "m1_chain_3", label = "M1 x3" },
	{ id = "m1_3_normal", label = "3M1 > Normal Punch" },
	{ id = "m1_2_cp_m1_np", label = "2M1 > CP > M1 > Normal Punch" },
	{ id = "cp_uppercut_normal", label = "CP > Uppercut > Normal Punch" },
	{ id = "uppercut_normal", label = "Uppercut > Normal Punch" },
	{ id = "m1_3_shove", label = "3M1 > Shove > M1" },
	{ id = "m1_3_cp", label = "3M1 > Consecutive Punches" },
	{ id = "downslam_cp", label = "Downslam > Consecutive Punches" },
	{ id = "uppercut_catch_shove", label = "Uppercut > Side Dash > Shove" },
	{ id = "shove_poke", label = "Shove > M1" },
	{ id = "normal_punch_poke", label = "Normal Punch" },
	{ id = "consecutive_punches", label = "Consecutive Punches" },
}
local PRACTICE_BY_ID: any = {}
for _, item in ipairs(PRACTICE_LIST) do
	PRACTICE_BY_ID[item.id] = item
end

local FIGHTS_BOOL: any = { "UseSkills", "UseCombos", "UseTechs", "UseDashes", "UseSideDashes", "AutoAim", "HumanAim", "GuardApproach" }
local FIGHTS_OPT_IN: any = { "UseUltimate" }
local FIGHTS_NUM: any = {
	Aggression = { 0, 1 },
	DashCooldown = { 0.5, 30 },
	SkillCooldown = { 0.5, 30 },
	ForwardDashCooldown = { 0.5, 30 },
	SideDashCooldown = { 0.2, 30 },
	UltimateHealth = { 0.1, 0.85 },
	UltimateFarMin = { 6, 30 },
}
local ULTIMATE_MODE_VALUES: any = { Auto = true, Recover = true, Counter = true }
local SKILL_CD_DEFAULTS: any = { NormalPunch = 20.0, ConsecutivePunches = 15.0, Shove = 10.0, Uppercut = 20.0 }
local SKILL_CD_FIELDS: any = { "NormalPunch", "ConsecutivePunches", "Shove", "Uppercut" }
local BLOCK_BOOL: any = {
	"blockM1", "blockDash", "blockConsecutivePunches",
	"facingCheck", "autoM1", "rotate", "Humanize",
}
local BLOCK_NUM: any = {
	rescale = { 0.25, 2.5 },
	ReactionMin = { 0.04, 1.0 },
	ReactionMax = { 0.05, 1.5 },
	SlowChance = { 0, 0.5 },
	SlowExtraMax = { 0, 0.5 },
	MissChance = { 0, 0.5 },
	HoldJitter = { 0, 0.25 },
	CounterDelayMin = { 0.02, 0.8 },
	CounterDelayMax = { 0.03, 1.0 },
}
local BRAIN_BOOL: any = { "Humanize", "LearnEverything" }
local BRAIN_NUM: any = {
	LearningRate = { 0.001, 1 },
	Exploration = { 0, 1 },
	SaveEvery = { 1, 200 },
	APMLimit = { 30, 1000 },
	PatternWeight = { 0, 2 },
}
local TRAIN_FIELDS: any = { "sideDashes", "dashes", "combos", "normalPunch", "consecutivePunches", "shove", "uppercut" }
local RECORDER_NUM: any = { MaxEvents = { 64, 20000 }, MinSamples = { 1, 20 } }
local EXTRAS_BOOL: any = {
	"AutoPersist", "OpponentAdaptation", "ComboPractice",
	"AutoRecover", "RecoverRejoin", "AutoWake", "KeybindGuard",
}
local EXTRAS_NUM: any = {
	AdaptStrength = { 0, 0.6 },
	RecoverDelay = { 0.5, 15 },
	WakeInterval = { 0.2, 2 },
}

local STYLE_VALUES: any = { Normal = true, Adaptive = true, Defensive = true, Aggressive = true }
local ROTATE_VALUES: any = { BodyGyro = true, Camera = true }
local TAG_VALUES: any = { neutral = true, turtle = true, rush = true, pressure = true }

local PROFILE_ORDER: any = { "balanced", "rush", "turtle", "techlab", "chaos" }
local PROFILE_LABELS: any = {
	balanced = "BALANCED",
	rush = "RUSH",
	turtle = "TURTLE",
	techlab = "TECH LAB",
	chaos = "CHAOS",
	custom = "CUSTOM",
}
local PROFILE_OVERRIDES: any = {
	balanced = {},
	rush = {
		Fights = {
			Style = "Aggressive",
			Aggression = 0.8,
			DashCooldown = 2.5,
			SkillCooldown = 3.0,
			ForwardDashCooldown = 3.5,
			SideDashCooldown = 1.4,
			SkillCooldowns = { NormalPunch = 16.0, ConsecutivePunches = 12.0, Shove = 8.0, Uppercut = 16.0 },
		},
		AutoBlock = {
			ReactionMin = 0.04, ReactionMax = 0.06, SlowChance = 0.01, SlowExtraMax = 0.03,
			MissChance = 0.0, HoldJitter = 0.015, CounterDelayMin = 0.025, CounterDelayMax = 0.05,
		},
		Brain = { LearningRate = 0.45, Exploration = 0.1, APMLimit = 520 },
		Extras = { AdaptStrength = 0.24, AutoWake = true },
	},
	turtle = {
		Fights = {
			Style = "Defensive",
			Aggression = 0.36,
			GuardApproach = true,
			DashCooldown = 4.0,
			SkillCooldown = 5.0,
			ForwardDashCooldown = 6.0,
			SideDashCooldown = 2.4,
		},
		AutoBlock = {
			ReactionMin = 0.05, ReactionMax = 0.085, SlowChance = 0.03, SlowExtraMax = 0.06,
			MissChance = 0.0, HoldJitter = 0.025, CounterDelayMin = 0.04, CounterDelayMax = 0.09,
		},
		Brain = { LearningRate = 0.28, Exploration = 0.04, APMLimit = 340 },
		Extras = { AdaptStrength = 0.22 },
	},
	techlab = {
		Fights = {
			Style = "Adaptive",
			Aggression = 0.5,
			ForwardDashCooldown = 3.2,
			SideDashCooldown = 1.4,
			SkillCooldowns = { NormalPunch = 14.0, ConsecutivePunches = 10.0, Shove = 7.0, Uppercut = 14.0 },
		},
		AutoBlock = {
			ReactionMin = 0.04, ReactionMax = 0.065, SlowChance = 0.015, SlowExtraMax = 0.04,
			MissChance = 0.0, HoldJitter = 0.02, CounterDelayMin = 0.03, CounterDelayMax = 0.065,
		},
		Brain = { LearningRate = 0.5, Exploration = 0.14, APMLimit = 540, LearnEverything = true },
		Extras = { AdaptStrength = 0.24, AutoWake = true },
	},
	chaos = {
		Fights = {
			Style = "Aggressive",
			Aggression = 0.9,
			DashCooldown = 1.8,
			SkillCooldown = 2.0,
			ForwardDashCooldown = 2.2,
			SideDashCooldown = 1.0,
			SkillCooldowns = { NormalPunch = 10.0, ConsecutivePunches = 7.0, Shove = 5.0, Uppercut = 10.0 },
		},
		AutoBlock = {
			ReactionMin = 0.04, ReactionMax = 0.06, SlowChance = 0.01, SlowExtraMax = 0.03,
			MissChance = 0.0, HoldJitter = 0.015, CounterDelayMin = 0.02, CounterDelayMax = 0.04,
		},
		Brain = { LearningRate = 0.65, Exploration = 0.22, APMLimit = 600, LearnEverything = true },
		Extras = {
			AdaptStrength = 0.36,
			ComboPractice = true,
			ComboTarget = "m1_3_normal",
			AutoRecover = true,
			RecoverRejoin = true,
			RecoverDelay = 1.5,
			AutoWake = true,
			WakeInterval = 0.35,
		},
	},
}

local KEY_ORDER: any = { "Toggle", "Gui", "AutoBlock" }
local KEY_DEFAULTS: any = { Toggle = "E", Gui = "RightControl", AutoBlock = "B" }
local KEY_RESERVED: any = { F = true, LeftShift = true, RightShift = true, Escape = true, Unknown = true }
local VALID_KEY_NAMES: any = {}
do
	local ok, items = pcall(function()
		return Enum.KeyCode:GetEnumItems()
	end)
	if ok and type(items) == "table" then
		for _, item in ipairs(items) do
			if item ~= nil and type(item.Name) == "string" then
				VALID_KEY_NAMES[item.Name] = true
			end
		end
	end
end

local started: any = false
local heartbeatConn: any = nil
local charAddedConn: any = nil
local humanoidConn: any = nil
local watchedCharacter: any = nil
local loadedConfig: any = false
local configSavedAt: any = 0
local lastFingerprint: any = ""
local lastConfigCheck: any = 0
local lastKeybindCheck: any = 0
local pendingSaveAt: any = 0
local savingConfig: any = false
local applyingProfile: any = false
local shareInfo: any = { action = "idle", message = "No export yet.", at = 0, path = SHARE_PATH }
local exportInfo: any = { action = "idle", message = "No export yet.", at = 0 }

local adapt: any = {
	profiles = {},
	currentKey = "",
	currentTag = "neutral",
	stickyCharacter = nil,
	samples = 0,
	lastSampleAt = 0,
	lastUpdatedAt = 0,
	lastSaveAt = 0,
	dirty = false,
}
local practice: any = {
	target = "m1_chain_3",
	reps = 0,
	landed = 0,
	lastResult = "idle",
	lastDealt = 0,
	lastAt = 0,
}
local recovery: any = {
	deaths = 0,
	recoveries = 0,
	wakes = 0,
	rejoinAttempts = 0,
	status = "idle",
	diedAt = 0,
	awaitingRespawn = false,
	pendingRejoinAt = 0,
	rejoinTries = 0,
	rejoinInFlight = false,
	rejoinToken = 0,
	wakeAt = 0,
	nextWakeAt = 0,
	wakeAttempts = 0,
	wasStunned = false,
	lastWakeAt = 0,
}

local MAX_REJOIN_ATTEMPTS: any = 3

local fsFunction: any

fsFunction = function(name: any): any
	local ok, fn = pcall(function()
		if type(_G) == "table" then
			local f: any = _G[name]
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

local encodeJson: any

encodeJson = function(value: any): any
	local ok, encoded = pcall(function()
		return httpService:JSONEncode(value)
	end)
	if ok and type(encoded) == "string" then
		return encoded
	end
	return nil
end

local decodeJson: any

decodeJson = function(text: any): any
	if type(text) ~= "string" or #text == 0 or #text > 2000000 then
		return nil
	end
	local ok, decoded = pcall(function()
		return httpService:JSONDecode(text)
	end)
	if ok and type(decoded) == "table" then
		return decoded
	end
	return nil
end

local readTextFile: any

readTextFile = function(path: any): any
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
	local ok, raw = pcall(readFn, path)
	if ok and type(raw) == "string" and #raw > 0 then
		return raw
	end
	return nil
end

local writeTextFile: any

writeTextFile = function(path: any, text: any): boolean
	if type(text) ~= "string" then
		return false
	end
	local writeFn: any = fsFunction("writefile")
	if writeFn == nil then
		return false
	end
	local makeFn: any = fsFunction("makefolder")
	if makeFn ~= nil then
		pcall(makeFn, FOLDER)
	end
	local ok: any = pcall(writeFn, path, text)
	return ok == true
end

local readJsonFile: any

readJsonFile = function(path: any): any
	local raw: any = readTextFile(path)
	if raw == nil then
		return nil
	end
	return decodeJson(raw)
end

local writeJsonFile: any

writeJsonFile = function(path: any, value: any): (boolean, string)
	local encoded: any = encodeJson(value)
	if encoded == nil then
		return false, "JSON encode failed."
	end
	if writeTextFile(path, encoded) then
		return true, path
	end
	return false, "File access is not enabled."
end

local clipboardWrite: any

clipboardWrite = function(text: any): boolean
	local fn: any = fsFunction("setclipboard")
	if fn == nil then
		return false
	end
	local ok: any = pcall(fn, text)
	return ok == true
end

local clipboardRead: any

clipboardRead = function(): any
	local fn: any = fsFunction("getclipboard")
	if fn == nil then
		return nil
	end
	local ok, text = pcall(fn)
	if ok and type(text) == "string" then
		return text
	end
	return nil
end

local finiteNumber: any

finiteNumber = function(value: any, lo: any, hi: any, fallback: any): number
	local n: any = tonumber(value)
	if n == nil or n ~= n or n == math.huge or n == -math.huge then
		return fallback
	end
	return math.clamp(n, lo, hi)
end

local cleanString: any

cleanString = function(value: any, fallback: any, maxLength: any): string
	if type(value) ~= "string" then
		return fallback
	end
	if #value == 0 or #value > maxLength then
		return fallback
	end
	return value
end

local niceName: any

niceName = function(value: any): string
	if type(value) ~= "string" then
		return "enemy"
	end
	local cleaned: any = string.gsub(value, "[%c]", " ")
	cleaned = string.sub(cleaned, 1, 40)
	if cleaned == "" then
		return "enemy"
	end
	return cleaned
end

local isValidKeyName: any

isValidKeyName = function(name: any): boolean
	if type(name) ~= "string" or #name == 0 or #name > 32 or KEY_RESERVED[name] then
		return false
	end
	if next(VALID_KEY_NAMES) ~= nil then
		return VALID_KEY_NAMES[name] == true
	end
	return string.match(name, "^[%w_]+$") ~= nil
end

local isUsableOrUnbound: any

isUsableOrUnbound = function(name: any): boolean
	return name == "" or isValidKeyName(name)
end

local capturePreferences: any

capturePreferences = function(source: any): any
	local src: any = type(source) == "table" and source or CONFIG
	local out: any = {
		Fights = { SkillCooldowns = {} },
		AutoBlock = {},
		Brain = { TrainTypes = {} },
		Recorder = {},
		Keys = {},
		Extras = {},
	}
	local fights: any = type(src.Fights) == "table" and src.Fights or CONFIG.Fights
	local block: any = type(src.AutoBlock) == "table" and src.AutoBlock or CONFIG.AutoBlock
	local brain: any = type(src.Brain) == "table" and src.Brain or CONFIG.Brain
	local rec: any = type(src.Recorder) == "table" and src.Recorder or CONFIG.Recorder
	local keys: any = type(src.Keys) == "table" and src.Keys or CONFIG.Keys
	local extras: any = type(src.Extras) == "table" and src.Extras or CONFIG.Extras

	local moveset: any = cleanString(fights.Moveset, "StrongestHero", 32)
	if moveset ~= "StrongestHero" and moveset ~= "Auto" then
		moveset = "StrongestHero"
	end
	out.Fights.Moveset = moveset
	local style: any = cleanString(fights.Style, "Normal", 16)
	out.Fights.Style = STYLE_VALUES[style] and style or "Normal"
	local ultMode: any = cleanString(fights.UltimateMode, "Auto", 16)
	out.Fights.UltimateMode = ULTIMATE_MODE_VALUES[ultMode] and ultMode or "Auto"
	for _, field in ipairs(FIGHTS_BOOL) do
		out.Fights[field] = fights[field] ~= false
	end
	for _, field in ipairs(FIGHTS_OPT_IN) do
		out.Fights[field] = fights[field] == true
	end
	for field, range in pairs(FIGHTS_NUM) do
		out.Fights[field] = finiteNumber(fights[field], range[1], range[2], range[1])
	end
	local skillCfg: any = type(fights.SkillCooldowns) == "table" and fights.SkillCooldowns or {}
	for _, field in ipairs(SKILL_CD_FIELDS) do
		out.Fights.SkillCooldowns[field] = finiteNumber(skillCfg[field], 0.5, 90, SKILL_CD_DEFAULTS[field])
	end

	for _, field in ipairs(BLOCK_BOOL) do
		out.AutoBlock[field] = block[field] ~= false
	end
	for field, range in pairs(BLOCK_NUM) do
		out.AutoBlock[field] = finiteNumber(block[field], range[1], range[2], range[1])
	end
	local rotate: any = cleanString(block.rotateMethod, "BodyGyro", 16)
	out.AutoBlock.rotateMethod = ROTATE_VALUES[rotate] and rotate or "BodyGyro"

	for _, field in ipairs(BRAIN_BOOL) do
		out.Brain[field] = brain[field] ~= false
	end
	for field, range in pairs(BRAIN_NUM) do
		out.Brain[field] = finiteNumber(brain[field], range[1], range[2], range[1])
	end
	out.Brain.AimStyle = cleanString(brain.AimStyle, "Human", 24)
	local trainTypes: any = type(brain.TrainTypes) == "table" and brain.TrainTypes or {}
	for _, field in ipairs(TRAIN_FIELDS) do
		out.Brain.TrainTypes[field] = trainTypes[field] ~= false
	end

	for field, range in pairs(RECORDER_NUM) do
		out.Recorder[field] = math.floor(finiteNumber(rec[field], range[1], range[2], range[1]))
	end

	for _, target in ipairs(KEY_ORDER) do
		out.Keys[target] = cleanString(keys[target], KEY_DEFAULTS[target], 32)
	end

	for _, field in ipairs(EXTRAS_BOOL) do
		out.Extras[field] = extras[field] ~= false
	end
	for field, range in pairs(EXTRAS_NUM) do
		out.Extras[field] = finiteNumber(extras[field], range[1], range[2], range[1])
	end
	local profile: any = cleanString(extras.ActiveProfile, "custom", 24)
	if profile ~= "custom" and not PROFILE_LABELS[profile] then
		profile = "custom"
	end
	out.Extras.ActiveProfile = profile
	local combo: any = cleanString(extras.ComboTarget, "m1_chain_3", 32)
	out.Extras.ComboTarget = PRACTICE_BY_ID[combo] ~= nil and combo or "m1_chain_3"
	return out
end

local applyPreferences: any

applyPreferences = function(raw: any): boolean
	if type(raw) ~= "table" then
		return false
	end
	local changed: any = false
	if type(raw.Fights) == "table" then
		local f: any = raw.Fights
		if type(f.Moveset) == "string" and #f.Moveset > 0 and #f.Moveset <= 32 then
			local moveset: any = f.Moveset
			if moveset ~= "StrongestHero" and moveset ~= "Auto" then
				moveset = "StrongestHero"
			end
			if CONFIG.Fights.Moveset ~= moveset then
				CONFIG.Fights.Moveset = moveset
				changed = true
			end
		end
		if type(f.Style) == "string" and STYLE_VALUES[f.Style] and CONFIG.Fights.Style ~= f.Style then
			CONFIG.Fights.Style = f.Style
			changed = true
		end
		if type(f.UltimateMode) == "string" and ULTIMATE_MODE_VALUES[f.UltimateMode] and CONFIG.Fights.UltimateMode ~= f.UltimateMode then
			CONFIG.Fights.UltimateMode = f.UltimateMode
			changed = true
		end
		for _, field in ipairs(FIGHTS_BOOL) do
			if type(f[field]) == "boolean" and CONFIG.Fights[field] ~= f[field] then
				CONFIG.Fights[field] = f[field]
				changed = true
			end
		end
		for _, field in ipairs(FIGHTS_OPT_IN) do
			if type(f[field]) == "boolean" and CONFIG.Fights[field] ~= f[field] then
				CONFIG.Fights[field] = f[field]
				changed = true
			end
		end
		for field, range in pairs(FIGHTS_NUM) do
			if type(f[field]) == "number" then
				local v: any = finiteNumber(f[field], range[1], range[2], CONFIG.Fights[field])
				if CONFIG.Fights[field] ~= v then
					CONFIG.Fights[field] = v
					changed = true
				end
			end
		end
		if type(f.SkillCooldowns) == "table" then
			for _, field in ipairs(SKILL_CD_FIELDS) do
				local value: any = f.SkillCooldowns[field]
				if type(value) == "number" then
					local v: any = finiteNumber(value, 0.5, 90, CONFIG.Fights.SkillCooldowns[field])
					if CONFIG.Fights.SkillCooldowns[field] ~= v then
						CONFIG.Fights.SkillCooldowns[field] = v
						changed = true
					end
				end
			end
		end
	end
	if type(raw.AutoBlock) == "table" then
		local b: any = raw.AutoBlock
		for _, field in ipairs(BLOCK_BOOL) do
			if type(b[field]) == "boolean" and CONFIG.AutoBlock[field] ~= b[field] then
				CONFIG.AutoBlock[field] = b[field]
				changed = true
			end
		end
		for field, range in pairs(BLOCK_NUM) do
			if type(b[field]) == "number" then
				local v: any = finiteNumber(b[field], range[1], range[2], CONFIG.AutoBlock[field])
				if CONFIG.AutoBlock[field] ~= v then
					CONFIG.AutoBlock[field] = v
					changed = true
				end
			end
		end
		if type(b.rotateMethod) == "string" and ROTATE_VALUES[b.rotateMethod] and CONFIG.AutoBlock.rotateMethod ~= b.rotateMethod then
			CONFIG.AutoBlock.rotateMethod = b.rotateMethod
			changed = true
		end
	end
	if type(raw.Brain) == "table" then
		local br: any = raw.Brain
		for _, field in ipairs(BRAIN_BOOL) do
			if type(br[field]) == "boolean" and CONFIG.Brain[field] ~= br[field] then
				CONFIG.Brain[field] = br[field]
				changed = true
			end
		end
		for field, range in pairs(BRAIN_NUM) do
			if type(br[field]) == "number" then
				local v: any = finiteNumber(br[field], range[1], range[2], CONFIG.Brain[field])
				if CONFIG.Brain[field] ~= v then
					CONFIG.Brain[field] = v
					changed = true
				end
			end
		end
		if type(br.AimStyle) == "string" and #br.AimStyle > 0 and #br.AimStyle <= 24 and CONFIG.Brain.AimStyle ~= br.AimStyle then
			CONFIG.Brain.AimStyle = br.AimStyle
			changed = true
		end
		if type(br.TrainTypes) == "table" then
			if type(CONFIG.Brain.TrainTypes) ~= "table" then
				CONFIG.Brain.TrainTypes = {}
			end
			for _, field in ipairs(TRAIN_FIELDS) do
				if type(br.TrainTypes[field]) == "boolean" and CONFIG.Brain.TrainTypes[field] ~= br.TrainTypes[field] then
					CONFIG.Brain.TrainTypes[field] = br.TrainTypes[field]
					changed = true
				end
			end
		end
	end
	if type(raw.Recorder) == "table" then
		for field, range in pairs(RECORDER_NUM) do
			if type(raw.Recorder[field]) == "number" then
				local v: any = math.floor(finiteNumber(raw.Recorder[field], range[1], range[2], CONFIG.Recorder[field]))
				if CONFIG.Recorder[field] ~= v then
					CONFIG.Recorder[field] = v
					changed = true
				end
			end
		end
	end
	if type(raw.Keys) == "table" then
		for _, target in ipairs(KEY_ORDER) do
			local value: any = raw.Keys[target]
			if type(value) == "string" and #value <= 32 and CONFIG.Keys[target] ~= value then
				CONFIG.Keys[target] = value
				changed = true
			end
		end
	end
	if type(raw.Extras) == "table" then
		local ex: any = raw.Extras
		for _, field in ipairs(EXTRAS_BOOL) do
			if type(ex[field]) == "boolean" and CONFIG.Extras[field] ~= ex[field] then
				CONFIG.Extras[field] = ex[field]
				changed = true
			end
		end
		for field, range in pairs(EXTRAS_NUM) do
			if type(ex[field]) == "number" then
				local v: any = finiteNumber(ex[field], range[1], range[2], CONFIG.Extras[field])
				if CONFIG.Extras[field] ~= v then
					CONFIG.Extras[field] = v
					changed = true
				end
			end
		end
		if type(ex.ActiveProfile) == "string" and PROFILE_LABELS[ex.ActiveProfile] and CONFIG.Extras.ActiveProfile ~= ex.ActiveProfile then
			CONFIG.Extras.ActiveProfile = ex.ActiveProfile
			changed = true
		end
		if type(ex.ComboTarget) == "string" and PRACTICE_BY_ID[ex.ComboTarget] ~= nil and CONFIG.Extras.ComboTarget ~= ex.ComboTarget then
			CONFIG.Extras.ComboTarget = ex.ComboTarget
			changed = true
		end
	end
	return changed
end

local keybindGuardOn: any

keybindGuardOn = function(): boolean
	return CONFIG.Extras == nil or CONFIG.Extras.KeybindGuard ~= false
end

local hasActiveMaster: any

hasActiveMaster = function(): boolean
	return (CONFIG.Fights ~= nil and CONFIG.Fights.Enabled == true) or (CONFIG.AutoBlock ~= nil and CONFIG.AutoBlock.Enabled == true)
end

local clearAdaptCurrent: any

clearAdaptCurrent = function()
	adapt.currentKey = ""
	adapt.currentTag = "neutral"
	adapt.stickyCharacter = nil
end

local forceMastersOff: any

forceMastersOff = function()
	CONFIG.Fights.Enabled = false
	CONFIG.AutoBlock.Enabled = false
	CONFIG.Brain.Training = false
	CONFIG.Brain.LearnFromMe = false
	CONFIG.Recorder.Enabled = false
end

local preferencesFingerprint: any

preferencesFingerprint = function(): string
	local prefs: any = capturePreferences(CONFIG)
	prefs.Extras.ActiveProfile = "fixed"
	local encoded: any = encodeJson(prefs)
	return encoded or ""
end

local enforceKeybinds: any

enforceKeybinds = function(): number
	if type(CONFIG.Keys) ~= "table" then
		CONFIG.Keys = {}
	end
	local used: any = {}
	local fixed: any = 0
	for _, target in ipairs(KEY_ORDER) do
		local name: any = CONFIG.Keys[target]
		if not isValidKeyName(name) or used[name] == true then
			local fallback: any = KEY_DEFAULTS[target] or ""
			if used[fallback] == true or not isValidKeyName(fallback) then
				fallback = ""
			end
			if CONFIG.Keys[target] ~= fallback then
				fixed += 1
			end
			CONFIG.Keys[target] = fallback
			name = fallback
		end
		if name ~= "" then
			used[name] = true
		end
	end
	return fixed
end

local profileWithOverrides: any

profileWithOverrides = function(id: any): any
	local prefs: any = capturePreferences(SSF.Defaults)
	local overrides: any = PROFILE_OVERRIDES[id]
	if type(overrides) == "table" then
		for section, values in pairs(overrides) do
			if type(prefs[section]) == "table" and type(values) == "table" then
				for key, value in pairs(values) do
					if type(value) == "table" and type(prefs[section][key]) == "table" then
						for nestedKey, nestedValue in pairs(value) do
							prefs[section][key][nestedKey] = nestedValue
						end
					else
						prefs[section][key] = value
					end
				end
			end
		end
	end
	prefs.Extras.ActiveProfile = id
	return prefs
end

function Extras.getProfiles()
	local out: any = {}
	for _, id in ipairs(PROFILE_ORDER) do
		out[#out + 1] = { id = id, label = PROFILE_LABELS[id] or id }
	end
	return out
end

function Extras.profileLabel(id: any): string
	if type(id) == "string" then
		return PROFILE_LABELS[id] or "CUSTOM"
	end
	return "CUSTOM"
end

function Extras.saveConfig(): boolean
	if savingConfig then
		return false
	end
	savingConfig = true
	local payload: any = {
		format = "ssf-config",
		version = CONFIG_VERSION,
		savedAt = os.time(),
		scriptVersion = SSF.Version,
		preferences = capturePreferences(CONFIG),
	}
	local ok: any = writeJsonFile(CONFIG_PATH, payload)
	savingConfig = false
	if ok then
		configSavedAt = payload.savedAt
		lastFingerprint = preferencesFingerprint()
		pendingSaveAt = 0
		return true
	end
	return false
end

local migratePreferences: any

migratePreferences = function(raw: any, version: any): any
	if type(raw) ~= "table" then
		return raw
	end
	if version ~= nil and version >= CONFIG_VERSION then
		return raw
	end
	local out: any = {}
	for section, values in pairs(raw) do
		out[section] = values
	end
	if type(raw.Fights) == "table" then
		local fightsCopy: any = {}
		for key, value in pairs(raw.Fights) do
			fightsCopy[key] = value
		end
		if (tonumber(version) or 0) < 3 then
			fightsCopy.UseUltimate = nil
		end
		out.Fights = fightsCopy
	end
	for section, fields in pairs(LEGACY_TIMING_FIELDS) do
		local src: any = raw[section]
		if type(src) == "table" then
			local copy: any = {}
			for key, value in pairs(src) do
				copy[key] = value
			end
			for _, field in ipairs(fields) do
				copy[field] = nil
			end
			out[section] = copy
		end
	end
	return out
end

function Extras.loadConfig(): boolean
	local decoded: any = readJsonFile(CONFIG_PATH)
	local loaded: any = false
	if type(decoded) == "table" and type(decoded.preferences) == "table" then
		local version: any = tonumber(decoded.version) or 0
		applyPreferences(migratePreferences(decoded.preferences, version))
		loaded = true
		configSavedAt = tonumber(decoded.savedAt) or 0
	end
	forceMastersOff()
	if keybindGuardOn() then
		enforceKeybinds()
	end
	loadedConfig = loaded
	lastFingerprint = preferencesFingerprint()
	return loaded
end

function Extras.resetPreferences(): boolean
	applyingProfile = true
	applyPreferences(capturePreferences(SSF.Defaults))
	CONFIG.Extras.ActiveProfile = "custom"
	forceMastersOff()
	if keybindGuardOn() then
		enforceKeybinds()
	end
	applyingProfile = false
	lastFingerprint = preferencesFingerprint()
	Extras.saveConfig()
	return true
end

function Extras.applyProfile(id: any): (boolean, string)
	if type(id) ~= "string" or not PROFILE_LABELS[id] or id == "custom" then
		return false, "Unknown profile."
	end
	applyingProfile = true
	local prefs: any = profileWithOverrides(id)
	for _, target in ipairs(KEY_ORDER) do
		prefs.Keys[target] = CONFIG.Keys[target]
	end
	applyPreferences(prefs)
	CONFIG.Keys = CONFIG.Keys or {}
	for _, target in ipairs(KEY_ORDER) do
		CONFIG.Keys[target] = prefs.Keys[target]
	end
	forceMastersOff()
	if keybindGuardOn() then
		enforceKeybinds()
	end
	applyingProfile = false
	lastFingerprint = preferencesFingerprint()
	Extras.saveConfig()
	return true, "Applied " .. (PROFILE_LABELS[id] or id) .. " profile. Masters stay off."
end

function Extras.getConfigInfo()
	local readFn: any = fsFunction("readfile")
	local writeFn: any = fsFunction("writefile")
	return {
		path = CONFIG_PATH,
		loaded = loadedConfig,
		available = readFn ~= nil and writeFn ~= nil,
		autoPersist = CONFIG.Extras.AutoPersist ~= false,
		profile = CONFIG.Extras.ActiveProfile or "custom",
		profileLabel = Extras.profileLabel(CONFIG.Extras.ActiveProfile),
		savedAt = configSavedAt,
	}
end

function Extras.setAutoPersist(value: any): boolean
	CONFIG.Extras.AutoPersist = value == true
	if CONFIG.Extras.AutoPersist then
		Extras.saveConfig()
	end
	return CONFIG.Extras.AutoPersist
end

local saveAdaptation: any

saveAdaptation = function(): boolean
	local payload: any = {
		format = "ssf-adapt",
		version = 1,
		savedAt = os.time(),
		profiles = adapt.profiles,
	}
	local ok: any = writeJsonFile(ADAPT_PATH, payload)
	if ok then
		adapt.lastSaveAt = os.clock()
		adapt.dirty = false
	end
	return ok
end

local loadAdaptation: any

loadAdaptation = function(): boolean
	local decoded: any = readJsonFile(ADAPT_PATH)
	if type(decoded) ~= "table" or type(decoded.profiles) ~= "table" then
		return false
	end
	local clean: any = {}
	local count: any = 0
	for key, raw in pairs(decoded.profiles) do
		if count >= MAX_ADAPT_PROFILES then
			break
		end
		if type(key) == "string" and #key > 0 and #key <= 40 and type(raw) == "table" then
			local tag: any = tostring(raw.tag or "neutral")
			if not TAG_VALUES[tag] then
				tag = "neutral"
			end
			clean[key] = {
				samples = math.floor(finiteNumber(raw.samples, 0, 1000000, 0)),
				blockRate = finiteNumber(raw.blockRate, 0, 1, 0),
				dashRate = finiteNumber(raw.dashRate, 0, 1, 0),
				pressureRate = finiteNumber(raw.pressureRate, 0, 1, 0),
				closeRate = finiteNumber(raw.closeRate, 0, 1, 0),
				stunRate = finiteNumber(raw.stunRate, 0, 1, 0),
				tag = tag,
				lastSeen = math.floor(finiteNumber(raw.lastSeen, 0, 4102444800, 0)),
			}
			count += 1
		end
	end
	adapt.profiles = clean
	adapt.dirty = false
	return true
end

local resolveAdaptTarget: any

resolveAdaptTarget = function(): any
	local fightCfg: any = CONFIG.Fights
	if fightCfg == nil then
		return nil
	end
	if fightCfg.TargetMode == "Target" then
		adapt.stickyCharacter = nil
		local key: any = tostring(fightCfg.TargetKey or "")
		if key == "" then
			return nil
		end
		local ok, target = pcall(World.findByKey, key)
		if ok and type(target) == "table" and target.alive == true then
			return target
		end
		return nil
	end
	local ok, target = pcall(World.bestTarget, true, adapt.stickyCharacter)
	if ok and type(target) == "table" then
		adapt.stickyCharacter = target.character
		return target
	end
	adapt.stickyCharacter = nil
	return nil
end

local targetClosingSpeed: any

targetClosingSpeed = function(target: any): number
	if type(target) ~= "table" or target.position == nil or target.velocity == nil then
		return 0
	end
	local okMe, me = pcall(World.me)
	if not okMe or type(me) ~= "table" or me.position == nil or me.velocity == nil then
		return 0
	end
	local tx: any = tonumber(target.position.X)
	local tz: any = tonumber(target.position.Z)
	local mx: any = tonumber(me.position.X)
	local mz: any = tonumber(me.position.Z)
	if tx == nil or tz == nil or mx == nil or mz == nil then
		return 0
	end
	local dx: any = tx - mx
	local dz: any = tz - mz
	local dist: any = math.sqrt(dx * dx + dz * dz)
	if dist < 0.05 then
		return 0
	end
	local tvx: any = tonumber(target.velocity.X) or 0
	local tvz: any = tonumber(target.velocity.Z) or 0
	local mvx: any = tonumber(me.velocity.X) or 0
	local mvz: any = tonumber(me.velocity.Z) or 0
	return -(((tvx - mvx) * dx + (tvz - mvz) * dz) / dist)
end

local ensureAdaptProfile: any

ensureAdaptProfile = function(name: any): any
	local key: any = niceName(name)
	local profile: any = adapt.profiles[key]
	if type(profile) == "table" then
		return profile, key
	end
	local count: any = 0
	local oldestKey: any = nil
	local oldestSeen: any = math.huge
	for existingKey, item in pairs(adapt.profiles) do
		count += 1
		local seen: any = tonumber(item.lastSeen) or 0
		if seen < oldestSeen then
			oldestSeen = seen
			oldestKey = existingKey
		end
	end
	if count >= MAX_ADAPT_PROFILES and oldestKey ~= nil then
		adapt.profiles[oldestKey] = nil
	end
	profile = {
		samples = 0,
		blockRate = 0,
		dashRate = 0,
		pressureRate = 0,
		closeRate = 0,
		stunRate = 0,
		tag = "neutral",
		lastSeen = os.time(),
	}
	adapt.profiles[key] = profile
	return profile, key
end

local classifyAdapt: any

classifyAdapt = function(profile: any): string
	local blocking: any = tonumber(profile.blockRate) or 0
	local dashing: any = tonumber(profile.dashRate) or 0
	local pressure: any = tonumber(profile.pressureRate) or 0
	local close: any = tonumber(profile.closeRate) or 0
	if blocking >= 0.38 then
		return "turtle"
	end
	if dashing >= 0.22 or close >= 0.55 then
		return "rush"
	end
	if pressure >= 0.45 then
		return "pressure"
	end
	return "neutral"
end

local sampleOpponent: any

sampleOpponent = function(now: any)
	if CONFIG.Extras.OpponentAdaptation ~= true then
		clearAdaptCurrent()
		return
	end
	if CONFIG.Fights == nil or CONFIG.Fights.Enabled ~= true then
		clearAdaptCurrent()
		return
	end
	local target: any = resolveAdaptTarget()
	if target == nil then
		clearAdaptCurrent()
		return
	end
	if now - adapt.lastSampleAt < 0.45 then
		return
	end
	adapt.lastSampleAt = now
	local label: any = target.label
	if type(label) ~= "string" or label == "" then
		label = target.name
	end
	if type(label) ~= "string" or label == "" then
		label = "enemy"
	end
	local profile, key = ensureAdaptProfile(label)
	local alpha: any = 0.12
	local distance: any = tonumber(target.flatDistance) or tonumber(target.distance) or 999
	local closing: any = targetClosingSpeed(target)
	local blocking: any = target.blocking == true and 1 or 0
	local dashing: any = target.dashing == true and 1 or 0
	local pressure: any = (distance <= 11 and (dashing == 1 or closing >= 12)) and 1 or 0
	local close: any = distance <= 6 and 1 or 0
	local stunned: any = target.stunned == true and 1 or 0
	profile.blockRate += alpha * (blocking - profile.blockRate)
	profile.dashRate += alpha * (dashing - profile.dashRate)
	profile.pressureRate += alpha * (pressure - profile.pressureRate)
	profile.closeRate += alpha * (close - profile.closeRate)
	profile.stunRate += alpha * (stunned - profile.stunRate)
	profile.samples = math.min(1000000, (tonumber(profile.samples) or 0) + 1)
	profile.tag = classifyAdapt(profile)
	profile.lastSeen = os.time()
	adapt.currentKey = key
	adapt.currentTag = profile.tag
	adapt.samples += 1
	adapt.lastUpdatedAt = profile.lastSeen
	adapt.dirty = true
end

function Extras.adaptBias(planId: any, _ctx: any): number
	if type(planId) ~= "string" then
		return 0
	end
	local cfg: any = CONFIG.Extras
	if cfg == nil or cfg.OpponentAdaptation ~= true then
		return 0
	end
	local strength: any = math.clamp(tonumber(cfg.AdaptStrength) or 0.18, 0, 0.6)
	if strength <= 0 or adapt.currentKey == "" then
		return 0
	end
	local profile: any = adapt.profiles[adapt.currentKey]
	if type(profile) ~= "table" or (tonumber(profile.samples) or 0) < 2 then
		return 0
	end
	local b: any = 0
	local tag: any = profile.tag
	if tag == "turtle" then
		if planId == "downslam_cp" then
			b += 0.22
		elseif planId == "forward_dash" then
			b += 0.12
		elseif planId == "shove_poke" then
			b += 0.08
		elseif planId == "side_catch" then
			b += 0.06
		elseif planId == "consecutive_punches" then
			b -= 0.08
		elseif planId == "m1_chain_3" then
			b -= 0.04
		end
	elseif tag == "rush" then
		if planId == "side_evade" then
			b += 0.16
		elseif planId == "uppercut_normal" then
			b += 0.12
		elseif planId == "cp_uppercut_normal" then
			b += 0.08
		elseif planId == "m1_3_shove" then
			b += 0.06
		elseif planId == "m1_chain_3" then
			b += 0.05
		elseif planId == "forward_dash" then
			b -= 0.06
		end
	elseif tag == "pressure" then
		if planId == "side_catch" then
			b += 0.14
		elseif planId == "side_evade" then
			b += 0.12
		elseif planId == "retreat_guard" then
			b += 0.04
		elseif planId == "m1_chain_3" then
			b += 0.04
		end
	else
		if planId == "forward_dash" then
			b += 0.05
		elseif planId == "m1_chain_3" then
			b += 0.04
		end
	end
	if planId == "downslam_cp" then
		b += (tonumber(profile.blockRate) or 0) * 0.18
	elseif planId == "uppercut_normal" then
		b += (tonumber(profile.dashRate) or 0) * 0.16
	end
	return math.clamp(b * (strength / 0.18), -0.55, 0.55)
end

function Extras.getAdaptStats()
	local count: any = 0
	local list: any = {}
	for name, profile in pairs(adapt.profiles) do
		if type(profile) == "table" then
			count += 1
			list[#list + 1] = {
				name = name,
				tag = profile.tag,
				samples = profile.samples,
				blockRate = profile.blockRate,
				dashRate = profile.dashRate,
				pressureRate = profile.pressureRate,
				closeRate = profile.closeRate,
				lastSeen = profile.lastSeen,
			}
		end
	end
	for i = 1, #list - 1 do
		local bestIndex: any = i
		local bestSeen: any = tonumber(list[i].lastSeen) or 0
		for j = i + 1, #list do
			local seen: any = tonumber(list[j].lastSeen) or 0
			if seen > bestSeen then
				bestIndex = j
				bestSeen = seen
			end
		end
		if bestIndex ~= i then
			list[i], list[bestIndex] = list[bestIndex], list[i]
		end
	end
	return {
		enabled = CONFIG.Extras.OpponentAdaptation == true,
		strength = tonumber(CONFIG.Extras.AdaptStrength) or 0.18,
		tracked = count,
		currentName = adapt.currentKey ~= "" and adapt.currentKey or "none",
		currentTag = adapt.currentTag or "neutral",
		samples = adapt.samples,
		profiles = list,
		lastUpdatedAt = adapt.lastUpdatedAt,
	}
end

function Extras.resetAdaptation()
	adapt.profiles = {}
	clearAdaptCurrent()
	adapt.currentTag = "neutral"
	adapt.samples = 0
	adapt.lastUpdatedAt = 0
	adapt.dirty = true
	local ok: any = saveAdaptation()
	return ok
end

function Extras.setAdaptationEnabled(value: any): boolean
	CONFIG.Extras.OpponentAdaptation = value == true
	if not CONFIG.Extras.OpponentAdaptation then
		clearAdaptCurrent()
	end
	return CONFIG.Extras.OpponentAdaptation
end

local currentPracticeTarget: any

currentPracticeTarget = function(): string
	local target: any = CONFIG.Extras.ComboTarget
	if type(target) == "string" and PRACTICE_BY_ID[target] ~= nil then
		return target
	end
	CONFIG.Extras.ComboTarget = "m1_chain_3"
	return "m1_chain_3"
end

function Extras.practiceTarget(): any
	if CONFIG.Extras.ComboPractice ~= true then
		return nil
	end
	return currentPracticeTarget()
end

function Extras.getPracticeStats()
	local id: any = currentPracticeTarget()
	local item: any = PRACTICE_BY_ID[id]
	local reps: any = math.max(0, practice.reps)
	local landed: any = math.max(0, practice.landed)
	local rate: any = reps > 0 and landed / reps or 0
	return {
		enabled = CONFIG.Extras.ComboPractice == true,
		targetId = id,
		label = item and item.label or id,
		reps = reps,
		landed = landed,
		rate = rate,
		lastResult = practice.lastResult,
		lastDealt = practice.lastDealt,
		lastAt = practice.lastAt,
		targetCount = #PRACTICE_LIST,
	}
end

function Extras.setPracticeEnabled(value: any): boolean
	CONFIG.Extras.ComboPractice = value == true
	return CONFIG.Extras.ComboPractice
end

function Extras.setPracticeTarget(id: any): boolean
	if type(id) ~= "string" or PRACTICE_BY_ID[id] == nil then
		return false
	end
	CONFIG.Extras.ComboTarget = id
	practice.reps = 0
	practice.landed = 0
	practice.lastResult = "idle"
	practice.lastDealt = 0
	practice.lastAt = 0
	return true
end

function Extras.cyclePracticeTarget(): string
	local current: any = currentPracticeTarget()
	local found: any = 1
	for index, item in ipairs(PRACTICE_LIST) do
		if item.id == current then
			found = index
			break
		end
	end
	local nextIndex: any = (found % #PRACTICE_LIST) + 1
	Extras.setPracticeTarget(PRACTICE_LIST[nextIndex].id)
	return PRACTICE_LIST[nextIndex].id
end

function Extras.resetPractice()
	practice.reps = 0
	practice.landed = 0
	practice.lastResult = "idle"
	practice.lastDealt = 0
	practice.lastAt = 0
	return true
end

function Extras.notePlanLaunched(planId: any)
	if CONFIG.Extras.ComboPractice ~= true or planId ~= currentPracticeTarget() then
		return
	end
	practice.reps += 1
	practice.lastAt = os.clock()
	practice.lastResult = "running"
end

function Extras.notePlanSettled(planId: any, dealt: any, _taken: any)
	if CONFIG.Extras.ComboPractice ~= true or planId ~= currentPracticeTarget() then
		return
	end
	local damage: any = tonumber(dealt) or 0
	practice.lastDealt = damage
	practice.lastAt = os.clock()
	if damage > 0 then
		practice.landed += 1
		practice.lastResult = "landed"
	else
		practice.lastResult = "missed"
	end
end

local contextStats: any

contextStats = function(policy: any): (number, number)
	local contexts: any = 0
	local entries: any = 0
	if type(policy) ~= "table" then
		return 0, 0
	end
	local payload: any = policy.format == "ssf-brain-policy" and policy.payload or policy
	if type(payload) ~= "table" or type(payload.contexts) ~= "table" then
		return 0, 0
	end
	for _, plans in pairs(payload.contexts) do
		if type(plans) == "table" then
			contexts += 1
			for _ in pairs(plans) do
				entries += 1
			end
		end
	end
	return contexts, entries
end

function Extras.exportBrain(): (boolean, string)
	if type(Brain.exportPolicy) ~= "function" then
		return false, "Brain export is unavailable."
	end
	local okCall, policy = pcall(Brain.exportPolicy)
	if not okCall or type(policy) ~= "table" then
		return false, "Brain export failed."
	end
	local encoded: any = encodeJson(policy)
	if encoded == nil then
		return false, "Brain JSON encode failed."
	end
	local okFile: any = writeJsonFile(SHARE_PATH, policy)
	local okClip: any = clipboardWrite(encoded)
	if not okFile and not okClip then
		return false, "Export unavailable: no file or clipboard access."
	end
	local contexts, entries = contextStats(policy)
	local message: any = string.format("Brain exported: %d contexts, %d entries (%s).", contexts, entries, okFile and "file" or "clipboard")
	shareInfo = { action = "export", message = message, at = os.time(), path = SHARE_PATH }
	return true, message
end

local importCandidates: any

importCandidates = function(path: any): { any }
	local list: any = {}
	local fileValue: any = readJsonFile(path)
	if type(fileValue) == "table" then
		list[#list + 1] = { source = "file", decoded = fileValue }
	end
	local clipValue: any = decodeJson(clipboardRead())
	if type(clipValue) == "table" then
		list[#list + 1] = { source = "clipboard", decoded = clipValue }
	end
	return list
end

local fallbackReason: any

fallbackReason = function(okCall: any, message: any): string
	if okCall and type(message) == "string" and message ~= "" then
		return message
	end
	return "Import failed."
end

function Extras.importBrain(mode: any): (boolean, string)
	if type(Brain.importPolicy) ~= "function" then
		return false, "Brain import is unavailable."
	end
	local candidates: any = importCandidates(SHARE_PATH)
	if #candidates == 0 then
		return false, "No shared brain file or clipboard JSON found."
	end
	local importMode: any = mode == "replace" and "replace" or "merge"
	local lastReason: any = "Brain import failed."
	for _, candidate in ipairs(candidates) do
		local okCall, success, message = pcall(Brain.importPolicy, candidate.decoded, importMode)
		if okCall and success == true then
			local text: any = tostring(message or "Brain imported.")
			shareInfo = { action = "import_" .. importMode, message = text .. " (" .. candidate.source .. ")", at = os.time(), path = SHARE_PATH }
			return true, text
		end
		lastReason = fallbackReason(okCall, message)
	end
	return false, lastReason
end

function Extras.getShareInfo()
	return {
		path = shareInfo.path,
		action = shareInfo.action,
		message = shareInfo.message,
		at = shareInfo.at,
	}
end

function Extras.exportReplay(): (boolean, string)
	if type(Recorder.exportReplay) ~= "function" then
		return false, "Replay export is unavailable."
	end
	local okCall, replay = pcall(Recorder.exportReplay)
	if not okCall or type(replay) ~= "table" then
		return false, "Replay export failed."
	end
	local encoded: any = encodeJson(replay)
	if encoded == nil then
		return false, "Replay JSON encode failed."
	end
	local okFile: any = writeJsonFile(REPLAY_PATH, replay)
	local okClip: any = clipboardWrite(encoded)
	if not okFile and not okClip then
		return false, "Export unavailable: no file or clipboard access."
	end
	local count: any = tonumber(replay.eventCount) or 0
	local message: any = string.format("Replay exported: %d inputs, %.1fs (%s).", count, tonumber(replay.duration) or 0, okFile and "file" or "clipboard")
	exportInfo = { action = "replay", message = message, at = os.time() }
	return true, message
end

function Extras.importReplay(): (boolean, string)
	if type(Recorder.importReplay) ~= "function" then
		return false, "Replay import is unavailable."
	end
	local candidates: any = importCandidates(REPLAY_PATH)
	if #candidates == 0 then
		return false, "No replay file or clipboard JSON found."
	end
	local lastReason: any = "Replay import failed."
	for _, candidate in ipairs(candidates) do
		local okCall, success, message = pcall(Recorder.importReplay, candidate.decoded)
		if okCall and success == true then
			local text: any = tostring(message or "Replay imported.") .. " (" .. candidate.source .. ")"
			exportInfo = { action = "replay_import", message = text, at = os.time() }
			return true, text
		end
		lastReason = fallbackReason(okCall, message)
	end
	return false, lastReason
end

local safeCall: any

safeCall = function(target: any, method: any, ...: any): any
	if type(target) ~= "table" or type(target[method]) ~= "function" then
		return nil
	end
	local ok, value = pcall(target[method], ...)
	if ok then
		return value
	end
	return nil
end

function Extras.exportTelemetry(): (boolean, string)
	local telemetry: any = {
		format = "ssf-telemetry",
		version = 1,
		exportedAt = os.time(),
		scriptVersion = SSF.Version,
		scriptName = SSF.Name,
		config = capturePreferences(CONFIG),
		runtime = {
			fights = CONFIG.Fights.Enabled == true,
			autoBlock = CONFIG.AutoBlock.Enabled == true,
			training = CONFIG.Brain.Training == true,
			profile = CONFIG.Extras.ActiveProfile or "custom",
		},
		brain = safeCall(Brain, "getStats") or {},
		planScores = safeCall(Brain, "getPlanScores") or {},
		recorder = safeCall(Recorder, "getStats") or {},
		autoblock = safeCall(AutoBlock, "getStats") or {},
		adaptation = Extras.getAdaptStats(),
		practice = Extras.getPracticeStats(),
		recovery = Extras.getRecoveryStats(),
		keybinds = Extras.keybindReport(),
		exports = {
			share = Extras.getShareInfo(),
			last = { action = exportInfo.action, message = exportInfo.message, at = exportInfo.at },
		},
	}
	local encoded: any = encodeJson(telemetry)
	if encoded == nil then
		return false, "Telemetry JSON encode failed."
	end
	local okFile: any = writeJsonFile(TELEMETRY_PATH, telemetry)
	local okClip: any = clipboardWrite(encoded)
	if not okFile and not okClip then
		return false, "Export unavailable: no file or clipboard access."
	end
	local message: any = "Telemetry exported (" .. (okFile and "file" or "clipboard") .. ")."
	exportInfo = { action = "telemetry", message = message, at = os.time() }
	return true, message
end

function Extras.getExportInfo()
	return {
		action = exportInfo.action,
		message = exportInfo.message,
		at = exportInfo.at,
		configPath = CONFIG_PATH,
		adaptPath = ADAPT_PATH,
		sharePath = SHARE_PATH,
		replayPath = REPLAY_PATH,
		telemetryPath = TELEMETRY_PATH,
	}
end

function Extras.keybindReport()
	local report: {[string]: any} = {
		valid = true,
		conflicts = {},
		invalid = {},
		bindings = {},
		summary = "Keybinds clear.",
	}
	local byKey: any = {}
	for _, target in ipairs(KEY_ORDER) do
		local name: any = CONFIG.Keys and CONFIG.Keys[target]
		report.bindings[target] = name or ""
		if not isUsableOrUnbound(name) then
			report.valid = false
			report.invalid[#report.invalid + 1] = target
		elseif name ~= "" then
			byKey[name] = byKey[name] or {}
			table.insert(byKey[name], target)
		end
	end
	for key, targets in pairs(byKey) do
		if #targets > 1 then
			report.valid = false
			report.conflicts[#report.conflicts + 1] = { key = key, targets = targets }
		end
	end
	table.sort(report.conflicts, function(a: any, b: any): boolean
		return tostring(a.key) < tostring(b.key)
	end)
	if not report.valid then
		if #report.conflicts > 0 then
			local parts: any = {}
			for _, conflict in ipairs(report.conflicts) do
				parts[#parts + 1] = table.concat(conflict.targets, " + ") .. " -> " .. tostring(conflict.key)
			end
			report.summary = "CONFLICT: " .. table.concat(parts, "; ")
		elseif #report.invalid > 0 then
			report.summary = "INVALID: " .. table.concat(report.invalid, ", ")
		end
	end
	return report
end

function Extras.fixKeybindConflicts(): (number, string)
	local fixed: any = enforceKeybinds()
	if fixed > 0 then
		Extras.saveConfig()
		return fixed, string.format("Fixed %d keybind conflict%s.", fixed, fixed == 1 and "" or "s")
	end
	return 0, "Keybinds already clear."
end

local clearRejoinState: any

clearRejoinState = function()
	recovery.pendingRejoinAt = 0
	recovery.rejoinTries = 0
	recovery.rejoinInFlight = false
	recovery.rejoinToken += 1
end

local clearWakeState: any

clearWakeState = function()
	recovery.wakeAt = 0
	recovery.nextWakeAt = 0
	recovery.wakeAttempts = 0
	recovery.wasStunned = false
end

function Extras.getRecoveryStats()
	return {
		autoRecover = CONFIG.Extras.AutoRecover == true,
		rejoin = CONFIG.Extras.RecoverRejoin == true,
		autoWake = CONFIG.Extras.AutoWake == true,
		recoverDelay = tonumber(CONFIG.Extras.RecoverDelay) or 2.5,
		wakeInterval = tonumber(CONFIG.Extras.WakeInterval) or 0.55,
		deaths = recovery.deaths,
		recoveries = recovery.recoveries,
		wakes = recovery.wakes,
		rejoinAttempts = recovery.rejoinAttempts,
		rejoinTries = recovery.rejoinTries,
		rejoinInFlight = recovery.rejoinInFlight,
		maxRejoinAttempts = MAX_REJOIN_ATTEMPTS,
		awaitingRespawn = recovery.awaitingRespawn,
		status = recovery.status,
		diedAt = recovery.diedAt,
	}
end

function Extras.setAutoRecover(value: any): boolean
	CONFIG.Extras.AutoRecover = value == true
	if not CONFIG.Extras.AutoRecover then
		local wasRecovering: any = recovery.awaitingRespawn or recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0
		recovery.awaitingRespawn = false
		clearRejoinState()
		if wasRecovering and started then
			recovery.status = "idle"
		end
	end
	return CONFIG.Extras.AutoRecover
end

function Extras.setRecoverRejoin(value: any): boolean
	CONFIG.Extras.RecoverRejoin = value == true
	if not CONFIG.Extras.RecoverRejoin then
		local wasRejoining: any = recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0
		clearRejoinState()
		if wasRejoining and started then
			if CONFIG.Extras.AutoRecover == true and recovery.awaitingRespawn then
				recovery.status = "waiting respawn"
			else
				recovery.status = "idle"
			end
		end
	end
	return CONFIG.Extras.RecoverRejoin
end

function Extras.setAutoWake(value: any): boolean
	CONFIG.Extras.AutoWake = value == true
	if not CONFIG.Extras.AutoWake then
		clearWakeState()
	end
	return CONFIG.Extras.AutoWake
end

function Extras.wakeNow(): boolean
	if Input == nil or type(Input.tapKey) ~= "function" then
		return false
	end
	local ok: any = pcall(Input.tapKey, Enum.KeyCode.Space, 0.05)
	if ok then
		recovery.wakes += 1
		recovery.lastWakeAt = os.clock()
		recovery.status = "manual wake tap"
		return true
	end
	return false
end

local humanoidOf: any

humanoidOf = function(character: any): any
	if character == nil then
		return nil
	end
	local ok, hum = pcall(function()
		return character:FindFirstChildOfClass("Humanoid")
	end)
	if ok and hum ~= nil then
		return hum
	end
	return nil
end

local onCharacterDied: any

onCharacterDied = function()
	local now: any = os.clock()
	recovery.deaths += 1
	recovery.diedAt = now
	recovery.wakeAttempts = 0
	recovery.wasStunned = false
	if CONFIG.Extras.AutoRecover == true then
		recovery.awaitingRespawn = true
		if CONFIG.Extras.RecoverRejoin == true then
			recovery.pendingRejoinAt = now + math.clamp(tonumber(CONFIG.Extras.RecoverDelay) or 2.5, 0.5, 15)
			recovery.status = "recover queued"
		else
			recovery.status = "waiting respawn"
		end
	else
		recovery.status = "died"
	end
end

local watchCharacter: any

watchCharacter = function(character: any)
	watchedCharacter = character
	if humanoidConn ~= nil then
		humanoidConn:Disconnect()
		humanoidConn = nil
	end
	if character == nil then
		return
	end
	local hum: any = humanoidOf(character)
	if hum ~= nil then
		humanoidConn = hum.Died:Connect(function()
			if started and watchedCharacter == character then
				onCharacterDied()
			end
		end)
	end
	if started and CONFIG.Extras.AutoWake == true and hasActiveMaster() then
		recovery.wakeAt = os.clock() + 0.35
	end
end

local onCharacterAdded: any

onCharacterAdded = function(character: any)
	if not started then
		return
	end
	local wasAwaiting: any = recovery.awaitingRespawn
	local wasPending: any = recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0
	recovery.awaitingRespawn = false
	clearRejoinState()
	clearWakeState()
	watchCharacter(character)
	if wasAwaiting and CONFIG.Extras.AutoRecover == true then
		recovery.recoveries += 1
		recovery.status = "recovered"
	elseif wasAwaiting or wasPending then
		recovery.status = "respawned"
	end
end

local runAutoRejoin: any

runAutoRejoin = function()
	if recovery.rejoinInFlight then
		return
	end
	if recovery.rejoinTries >= MAX_REJOIN_ATTEMPTS then
		recovery.status = "rejoin failed"
		recovery.pendingRejoinAt = 0
		return
	end
	recovery.rejoinTries += 1
	recovery.rejoinAttempts += 1
	recovery.rejoinInFlight = true
	recovery.rejoinToken += 1
	local token: any = recovery.rejoinToken
	local attempt: any = recovery.rejoinTries
	recovery.status = string.format("rejoin attempt %d/%d", attempt, MAX_REJOIN_ATTEMPTS)
	task.spawn(function()
		local ok: any = pcall(function()
			teleportService:Teleport(game.PlaceId, player)
		end)
		if not started or token ~= recovery.rejoinToken then
			return
		end
		recovery.rejoinInFlight = false
		if ok then
			recovery.rejoinTries = 0
			recovery.pendingRejoinAt = 0
			recovery.status = "rejoin sent"
		elseif recovery.rejoinTries >= MAX_REJOIN_ATTEMPTS then
			recovery.pendingRejoinAt = 0
			recovery.status = "rejoin failed"
		else
			local delay: any = math.clamp(tonumber(CONFIG.Extras.RecoverDelay) or 2.5, 0.5, 15)
			recovery.pendingRejoinAt = os.clock() + delay
			recovery.status = "rejoin retry queued"
		end
	end)
end

local processRecovery: any

processRecovery = function(now: any)
	if CONFIG.Extras.AutoRecover ~= true or CONFIG.Extras.RecoverRejoin ~= true then
		if recovery.pendingRejoinAt > 0 or recovery.rejoinInFlight or recovery.rejoinTries > 0 then
			clearRejoinState()
		end
	elseif recovery.pendingRejoinAt > 0 and now >= recovery.pendingRejoinAt then
		recovery.pendingRejoinAt = 0
		runAutoRejoin()
	end
	if CONFIG.Extras.AutoWake ~= true or not hasActiveMaster() then
		clearWakeState()
		return
	end
	if recovery.wakeAt > 0 and now >= recovery.wakeAt then
		recovery.wakeAt = 0
		Extras.wakeNow()
	end
	local me: any = safeCall(World, "me")
	local character: any = me and me.character or player.Character
	if character == nil then
		recovery.wasStunned = false
		recovery.wakeAttempts = 0
		recovery.nextWakeAt = 0
		return
	end
	local stunned: any = false
	local okStun, value = pcall(World.isStunned, character)
	if okStun and value == true then
		stunned = true
	end
	if stunned then
		if not recovery.wasStunned then
			recovery.wasStunned = true
			recovery.wakeAttempts = 0
			recovery.nextWakeAt = 0
		end
		local interval: any = math.clamp(tonumber(CONFIG.Extras.WakeInterval) or 0.55, 0.2, 2)
		if recovery.wakeAttempts < 4 and now >= recovery.nextWakeAt then
			recovery.wakeAttempts += 1
			recovery.nextWakeAt = now + interval
			Extras.wakeNow()
		end
	else
		recovery.wasStunned = false
		recovery.wakeAttempts = 0
		recovery.nextWakeAt = 0
	end
end

local onHeartbeat: any

onHeartbeat = function()
	if not started then
		return
	end
	local now: any = os.clock()
	processRecovery(now)
	sampleOpponent(now)
	if now - lastKeybindCheck >= 1.0 then
		lastKeybindCheck = now
		if keybindGuardOn() and not applyingProfile then
			enforceKeybinds()
		end
	end
	if now - lastConfigCheck >= 0.8 then
		lastConfigCheck = now
		local autoPersist: any = CONFIG.Extras.AutoPersist ~= false
		if autoPersist and not applyingProfile then
			local fp: any = preferencesFingerprint()
			if fp ~= "" and fp ~= lastFingerprint then
				lastFingerprint = fp
				if CONFIG.Extras.ActiveProfile ~= "custom" then
					CONFIG.Extras.ActiveProfile = "custom"
				end
				pendingSaveAt = now + 0.8
			end
		end
		if pendingSaveAt > 0 and now >= pendingSaveAt then
			pendingSaveAt = 0
			if autoPersist then
				Extras.saveConfig()
			end
		end
	end
	if adapt.dirty and now - adapt.lastSaveAt >= 5 then
		saveAdaptation()
	end
end

function Extras.start()
	if started then
		return
	end
	started = true
	lastConfigCheck = 0
	lastKeybindCheck = 0
	Extras.loadConfig()
	loadAdaptation()
	watchCharacter(player.Character)
	charAddedConn = player.CharacterAdded:Connect(onCharacterAdded)
	heartbeatConn = runService.Heartbeat:Connect(onHeartbeat)
end

function Extras.stop()
	if not started then
		return
	end
	started = false
	if heartbeatConn ~= nil then
		heartbeatConn:Disconnect()
		heartbeatConn = nil
	end
	if charAddedConn ~= nil then
		charAddedConn:Disconnect()
		charAddedConn = nil
	end
	if humanoidConn ~= nil then
		humanoidConn:Disconnect()
		humanoidConn = nil
	end
	watchedCharacter = nil
	recovery.awaitingRespawn = false
	clearRejoinState()
	clearWakeState()
	recovery.status = "idle"
	lastConfigCheck = 0
	lastKeybindCheck = 0
	if adapt.dirty then
		saveAdaptation()
	end
	if CONFIG.Extras.AutoPersist ~= false or pendingSaveAt > 0 then
		Extras.saveConfig()
	end
	pendingSaveAt = 0
end

function Extras.destroy()
	Extras.stop()
end

SSF.Extras = Extras
