-- Input layer
local Input = {}
local Humanize = SSF.Humanize

local heldKeys = {}
local keyExpiry = {}
local mouseDown = false
local lastWatchdog = 0
local KEY_WATCHDOG = 3.0

local function sendKey(isDown, keyCode)
	if not keyCode then
		return false
	end
	return pcall(function()
		VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
	end)
end

local function pressMouseButton()
	if type(mouse1press) == "function" then
		local nativeOk = pcall(mouse1press)
		if nativeOk then
			return true
		end
	end
	return pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, true, game, 0)
	end)
end

local function releaseMouseButton()
	if type(mouse1release) == "function" then
		local nativeOk = pcall(mouse1release)
		if nativeOk then
			return true
		end
	end
	return pcall(function()
		VirtualInputManager:SendMouseButtonEvent(0, 0, 0, false, game, 0)
	end)
end

function Input.isDown(keyCode)
	return heldKeys[keyCode] == true
end

function Input.keyDown(keyCode, holdFor)
	if not keyCode then
		return
	end
	local already = heldKeys[keyCode] == true
	if not already then
		heldKeys[keyCode] = true
		sendKey(true, keyCode)
	end
	local duration = holdFor or KEY_WATCHDOG
	keyExpiry[keyCode] = os.clock() + math.max(0.02, duration)
end

function Input.keyUp(keyCode)
	if not keyCode then
		return
	end
	if heldKeys[keyCode] then
		heldKeys[keyCode] = nil
		keyExpiry[keyCode] = nil
		sendKey(false, keyCode)
	end
end

function Input.tapKey(keyCode, holdSeconds)
	if not keyCode then
		return
	end
	local hold = holdSeconds or Humanize.holdTime(0.045, 0.095)
	Input.keyDown(keyCode, hold + 0.25)
	task.delay(hold, function()
		if heldKeys[keyCode] and (keyExpiry[keyCode] or 0) <= os.clock() + 0.2 then
			Input.keyUp(keyCode)
		end
	end)
end

function Input.click(holdSeconds)
	local hold = holdSeconds or Humanize.holdTime(0.07, 0.13)
	if mouseDown then
		task.delay(0.03, function()
			if mouseDown then
				mouseDown = false
				releaseMouseButton()
			end
		end)
	end
	mouseDown = true
	pressMouseButton()
	task.delay(hold, function()
		if mouseDown then
			mouseDown = false
			releaseMouseButton()
		end
	end)
end

function Input.dash(dirKeyCode)
	local dir = dirKeyCode
	local dirWasDown = dir ~= nil and heldKeys[dir] == true
	if dir and not dirWasDown then
		Input.keyDown(dir, 0.45)
		task.delay(Humanize.range(0.025, 0.06), function()
			Input.tapKey(Enum.KeyCode.LeftShift, Humanize.holdTime(0.065, 0.125))
		end)
		task.delay(Humanize.range(0.16, 0.24), function()
			if not dirWasDown and heldKeys[dir] then
				Input.keyUp(dir)
			end
		end)
	else
		task.delay(Humanize.range(0.025, 0.06), function()
			Input.tapKey(Enum.KeyCode.LeftShift, Humanize.holdTime(0.065, 0.125))
		end)
	end
end

function Input.stop()
	for keyCode in heldKeys do
		sendKey(false, keyCode)
	end
	table.clear(heldKeys)
	table.clear(keyExpiry)
	if mouseDown then
		mouseDown = false
		releaseMouseButton()
	end
end

local watchdog = RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - lastWatchdog < 0.1 then
		return
	end
	lastWatchdog = now
	for keyCode, expiresAt in keyExpiry do
		if expiresAt <= now and heldKeys[keyCode] then
			Input.keyUp(keyCode)
		end
	end
end)

function Input.destroy()
	if watchdog then
		watchdog:Disconnect()
		watchdog = nil
	end
	Input.stop()
end

SSF.Input = Input
