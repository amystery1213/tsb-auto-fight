-- Input layer: continuous holds with idempotent keyDown plus timed taps
local Input: any = {}
local Humanize = SSF.Humanize

Input.syntheticUntil = 0
local heldKeys = {}
local keyExpiry = {}
local tapToken = {}
local mouseDown = false
local mouseToken = 0
local lastWatchdog = 0
local KEY_WATCHDOG = 3.0

local noteSynthetic: any

noteSynthetic = function()
	Input.syntheticUntil = math.max(Input.syntheticUntil or 0, os.clock() + 0.12)
end

local sendKey: any

sendKey = function(isDown: any, keyCode: any)
	if not keyCode then
		return false
	end
	noteSynthetic()
	return pcall(function()
		VirtualInputManager:SendKeyEvent(isDown, keyCode, false, game)
	end)
end

local pressMouseButton: any

pressMouseButton = function()
	noteSynthetic()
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

local releaseMouseButton: any

releaseMouseButton = function()
	noteSynthetic()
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

function Input.isDown(keyCode: any)
	return heldKeys[keyCode] == true
end

function Input.isHeld(keyCode: any)
	local ok, down = pcall(function()
		return UserInputService:IsKeyDown(keyCode)
	end)
	return ok and down == true
end

-- Holding a key only emits a press event on the first call; later calls just extend expiry.
function Input.keyDown(keyCode: any, holdFor: any)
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

function Input.keyUp(keyCode: any)
	if not keyCode then
		return
	end
	if heldKeys[keyCode] then
		heldKeys[keyCode] = nil
		keyExpiry[keyCode] = nil
		sendKey(false, keyCode)
	end
end

function Input.tapKey(keyCode: any, holdSeconds: any)
	if not keyCode then
		return
	end
	local hold = math.clamp(tonumber(holdSeconds) or Humanize.holdTime(0.03, 0.055), 0.015, 1.5)
	local token = (tapToken[keyCode] or 0) + 1
	tapToken[keyCode] = token
	Input.keyDown(keyCode, hold + 0.3)
	task.delay(hold, function()
		if tapToken[keyCode] == token and heldKeys[keyCode] then
			Input.keyUp(keyCode)
		end
	end)
end

function Input.click(holdSeconds: any)
	local hold = math.clamp(tonumber(holdSeconds) or Humanize.holdTime(0.035, 0.06), 0.015, 2)
	mouseToken += 1
	local token = mouseToken
	if mouseDown then
		mouseDown = false
		releaseMouseButton()
	end
	mouseDown = true
	pressMouseButton()
	task.delay(hold, function()
		if mouseToken == token and mouseDown then
			mouseDown = false
			releaseMouseButton()
		end
	end)
end

function Input.releaseMouse()
	mouseToken += 1
	if mouseDown then
		mouseDown = false
		releaseMouseButton()
	end
end

function Input.dash(dirKeyCode: any)
	local dir = dirKeyCode
	local temp = dir ~= nil and heldKeys[dir] ~= true
	if temp then
		Input.keyDown(dir, 0.4)
	end
	task.delay(Humanize.range(0.008, 0.016), function()
		Input.tapKey(Enum.KeyCode.Q, Humanize.holdTime(0.03, 0.05))
	end)
	if temp then
		task.delay(Humanize.range(0.09, 0.13), function()
			if heldKeys[dir] and temp then
				Input.keyUp(dir)
			end
		end)
	end
end

function Input.stop()
	for keyCode in heldKeys do
		sendKey(false, keyCode)
	end
	table.clear(heldKeys)
	table.clear(keyExpiry)
	table.clear(tapToken)
	mouseToken += 1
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
