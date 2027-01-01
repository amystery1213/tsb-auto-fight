local Humanize: any = {}

Humanize.profile = {
	ReactionMin = 0.04,
	ReactionMax = 0.07,
	SlowChance = 0.02,
	SlowExtraMax = 0.05,
	Rescale = 1.0,
}

local seed: any = (os.time() * 7919 + math.floor(os.clock() * 1000000)) % 2147483647
local rng: any = Random.new(seed)

function Humanize.rng()
	return rng:NextNumber()
end

function Humanize.range(minValue: any, maxValue: any)
	if maxValue < minValue then
		minValue, maxValue = maxValue, minValue
	end
	return minValue + (maxValue - minValue) * rng:NextNumber()
end

function Humanize.gaussian(mean: any, deviation: any, low: any, high: any)
	local u1: any = math.max(rng:NextNumber(), 1e-9)
	local u2: any = rng:NextNumber()
	local z: any = math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2)
	local value: any = mean + z * deviation
	if low then
		value = math.max(low, value)
	end
	if high then
		value = math.min(high, value)
	end
	return value
end

function Humanize.jitter(amount: any)
	if not amount or amount <= 0 then
		return 0
	end
	return (rng:NextNumber() * 2 - 1) * amount
end

function Humanize.chance(probability: any)
	if not probability or probability <= 0 then
		return false
	end
	if probability >= 1 then
		return true
	end
	return rng:NextNumber() < probability
end

function Humanize.now()
	return os.clock()
end

function Humanize.formatMs(seconds: any)
	return string.format("%d ms", math.floor(seconds * 1000 + 0.5))
end

function Humanize.setProfile(partial: any)
	if type(partial) ~= "table" then
		return Humanize.profile
	end
	for key, value in partial do
		if type(value) == "number" then
			Humanize.profile[key] = value
		end
	end
	return Humanize.profile
end

function Humanize.getProfile()
	local copy: any = {}
	for key, value in Humanize.profile do
		copy[key] = value
	end
	return copy
end

function Humanize.reactionDelay(minSeconds: any, maxSeconds: any, opts: any)
	opts = opts or {}
	local config: any = SSF and SSF.Config and SSF.Config.AutoBlock or nil
	local low: any = opts.min or minSeconds or (config and config.ReactionMin) or Humanize.profile.ReactionMin
	local high: any = opts.max or maxSeconds or (config and config.ReactionMax) or Humanize.profile.ReactionMax
	local slowChance: any = opts.slowChance or (config and config.SlowChance) or Humanize.profile.SlowChance
	local slowExtra: any = opts.slowExtra or (config and config.SlowExtraMax) or Humanize.profile.SlowExtraMax
	local scale: any = opts.scale or (config and config.rescale) or Humanize.profile.Rescale
	if high < low then
		low, high = high, low
	end
	low = math.max(0.01, low * scale)
	high = math.max(low, high * scale)
	local skew: any = rng:NextNumber() ^ 1.6
	local delay: any = low + (high - low) * skew
	if slowChance and slowChance > 0 and rng:NextNumber() < slowChance then
		delay += Humanize.range(0.02, math.max(0.02, slowExtra))
	end
	return math.clamp(delay, 0.01, 1.5)
end

function Humanize.holdTime(minSeconds: any, maxSeconds: any)
	local low: any = minSeconds or 0.04
	local high: any = maxSeconds or 0.075
	if high < low then
		low, high = high, low
	end
	return math.max(0.015, Humanize.range(low, high))
end

Humanize.apm = {}

local Governor: any = {}
Governor.__index = Governor

function Governor:tryConsume(cost: any, now: any)
	local amount: any = cost or 1
	local time: any = now or os.clock()
	local limit: any = self.limit
	local capacity: any = math.max(1, limit / 6)
	local refill: any = (time - self.last) * (limit / 60)
	if refill > 0 then
		self.tokens = math.min(capacity, self.tokens + refill)
		self.last = time
	end
	if self.tokens >= amount then
		self.tokens -= amount
		return true
	end
	return false
end

function Governor:setLimit(limit: any)
	self.limit = math.max(1, limit or 1)
	local capacity: any = math.max(1, self.limit / 6)
	self.tokens = math.min(self.tokens, capacity)
end

function Governor:getLimit()
	return self.limit
end

function Governor:available(now: any)
	local capacity: any = math.max(1, self.limit / 6)
	local refill: any = ((now or os.clock()) - self.last) * (self.limit / 60)
	if refill > 0 then
		self.tokens = math.min(capacity, self.tokens + refill)
		self.last = now or os.clock()
	end
	return self.tokens
end

function Humanize.apm.new(first: any, second: any)
	local limit: any = type(first) == "number" and first or (type(second) == "number" and second or 240)
	limit = math.max(1, limit)
	local capacity: any = math.max(1, limit / 6)
	return setmetatable({
		limit = limit,
		tokens = capacity,
		last = os.clock(),
	}, Governor)
end

setmetatable(Humanize.apm, {
	__call = function(_: any, first: any, second: any)
		return Humanize.apm.new(first, second)
	end,
})

SSF.Humanize = Humanize
