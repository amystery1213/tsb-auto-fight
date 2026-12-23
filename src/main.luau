-- Main wiring
local active = true
local hotkeyConnection = nil

local previousUnload = getgenv().sigmaandskibidifights_unload
if type(previousUnload) == "function" then
	pcall(previousUnload)
end
local legacyBlock = getgenv().M1AutoBlock
if type(legacyBlock) == "table" and type(legacyBlock.stop) == "function" then
	pcall(legacyBlock.stop)
end
for _, guiName in ipairs({"SigmaAndSkibidiFightsGui", "SigmaAndSkibidiGui", "SigmaAndShibiGui", "SkibidiAndSigmaGui"}) do
	local stale = PlayerGui:FindFirstChild(guiName)
	if stale then
		stale:Destroy()
	end
end

local humanize = SSF.Humanize
local world = SSF.World
local input = SSF.Input
local recorder = SSF.Recorder
local autoBlock = SSF.AutoBlock
local brain = SSF.Brain
local guiModule = SSF.Gui

local keyByName = {}
for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
	keyByName[item.Name] = item
end

local function keyFor(bindingName: any)
	local value = CONFIG.Keys[bindingName]
	if type(value) == "string" then
		return keyByName[value] or keyByName[value:upper()] or keyByName[value:lower()]
	end
	return nil
end

local api = {
	version = SSF.Version,
	name = SSF.Name,
	config = CONFIG,
	humanize = humanize,
	world = world,
	input = input,
	recorder = recorder,
	autoblock = autoBlock,
	brain = brain,
	enabled = false,
	gui = nil,
}

local function refreshGui()
	if api.gui and type(api.gui.refresh) == "function" then
		pcall(api.gui.refresh)
	end
end

local function setEnabled(enabled: any)
	enabled = enabled == true
	api.enabled = enabled
	CONFIG.Fights.Enabled = enabled
	CONFIG.AutoBlock.Enabled = enabled
	if brain and type(brain.setEnabled) == "function" then
		pcall(brain.setEnabled, enabled)
	end
	if autoBlock and type(autoBlock.setEnabled) == "function" then
		pcall(autoBlock.setEnabled, enabled)
	end
	if not enabled and input and type(input.stop) == "function" then
		pcall(input.stop)
	end
	refreshGui()
	return api.enabled
end

local function setAutoBlock(enabled: any)
	enabled = enabled == true
	CONFIG.AutoBlock.Enabled = enabled
	if autoBlock and type(autoBlock.setEnabled) == "function" then
		pcall(autoBlock.setEnabled, enabled)
	end
	refreshGui()
	return enabled
end

local function setTraining(enabled: any)
	enabled = enabled == true
	if brain and type(brain.setTraining) == "function" then
		pcall(brain.setTraining, enabled)
	end
	refreshGui()
	return enabled
end

local function setRecorder(enabled: any)
	enabled = enabled == true
	if recorder and type(recorder.setEnabled) == "function" then
		pcall(recorder.setEnabled, enabled)
	elseif CONFIG.Recorder ~= nil then
		CONFIG.Recorder.Enabled = enabled
	end
	refreshGui()
	return enabled
end

local function clearRecording()
	if recorder and type(recorder.clear) == "function" then
		local ok, cleared = pcall(recorder.clear)
		refreshGui()
		return ok and cleared == true
	end
	refreshGui()
	return false
end

local function setTargetMode(mode: any, key: any, label: any)
	local targetMode = mode == "Target" and "Target" or "Auto"
	if brain and type(brain.setTargetMode) == "function" then
		pcall(brain.setTargetMode, targetMode, key, label)
	else
		CONFIG.Fights.TargetMode = targetMode
		if targetMode == "Target" then
			CONFIG.Fights.TargetKey = tostring(key or "")
			CONFIG.Fights.TargetLabel = tostring(label or "")
		else
			CONFIG.Fights.TargetKey = ""
			CONFIG.Fights.TargetLabel = ""
		end
	end
	refreshGui()
	return targetMode
end

local function saveBrain()
	if brain and type(brain.save) == "function" then
		local ok, saved = pcall(brain.save)
		return ok and saved == true
	end
	return false
end

local function resetBrain()
	if brain and type(brain.resetLearning) == "function" then
		pcall(brain.resetLearning)
	end
	refreshGui()
	return true
end

local function unload()
	if not active then
		return true
	end
	active = false
	if hotkeyConnection then
		hotkeyConnection:Disconnect()
		hotkeyConnection = nil
	end
	if brain then
		if type(brain.setEnabled) == "function" then
			pcall(brain.setEnabled, false)
		end
		if type(brain.stop) == "function" then
			pcall(brain.stop)
		end
	end
	if recorder then
		if type(recorder.setEnabled) == "function" then
			pcall(recorder.setEnabled, false)
		end
		if type(recorder.save) == "function" then
			pcall(recorder.save)
		end
		if type(recorder.stop) == "function" then
			pcall(recorder.stop)
		end
	end
	if autoBlock then
		if type(autoBlock.setEnabled) == "function" then
			pcall(autoBlock.setEnabled, false)
		end
		if type(autoBlock.stop) == "function" then
			pcall(autoBlock.stop)
		end
	end
	if input then
		if type(input.stop) == "function" then
			pcall(input.stop)
		end
		if type(input.destroy) == "function" then
			pcall(input.destroy)
		end
	end
	if world and type(world.clear) == "function" then
		pcall(world.clear)
	end
	if api.gui then
		if type(api.gui.destroy) == "function" then
			pcall(api.gui.destroy)
		end
		api.gui = nil
	end
	CONFIG.Fights.Enabled = false
	CONFIG.AutoBlock.Enabled = false
	CONFIG.Recorder.Enabled = false
	if getgenv().sigmaandskibidifights == api then
		getgenv().sigmaandskibidifights = nil
	end
	if getgenv().sigmaandskibidifights_unload == unload then
		getgenv().sigmaandskibidifights_unload = nil
	end
	return true
end

api.setEnabled = setEnabled
api.setAutoBlock = setAutoBlock
api.setTraining = setTraining
api.setRecorder = setRecorder
api.clearRecording = clearRecording
api.setTargetMode = setTargetMode
api.setAutoTarget = function()
	return setTargetMode("Auto")
end
api.saveBrain = saveBrain
api.resetBrain = resetBrain
api.unload = unload
api.toggle = function()
	return setEnabled(not api.enabled)
end
api.toggleAutoBlock = function()
	return setAutoBlock(not CONFIG.AutoBlock.Enabled)
end

getgenv().sigmaandskibidifights = api

if brain and type(brain.start) == "function" then
	pcall(brain.start)
end
if autoBlock and type(autoBlock.start) == "function" then
	pcall(autoBlock.start)
end
if recorder and type(recorder.start) == "function" then
	pcall(recorder.start)
end
CONFIG.Fights.Enabled = false
CONFIG.AutoBlock.Enabled = false
if brain and type(brain.setEnabled) == "function" then
	pcall(brain.setEnabled, false)
end
if autoBlock and type(autoBlock.setEnabled) == "function" then
	pcall(autoBlock.setEnabled, false)
end
api.enabled = false

if guiModule and type(guiModule.build) == "function" then
	local built, gui = pcall(guiModule.build, api)
	if built and type(gui) == "table" then
		api.gui = gui
	else
		warn("SigmaAndSkibidi Fights: GUI failed to build (" .. tostring(gui) .. ")")
	end
end

hotkeyConnection = UserInputService.InputBegan:Connect(function(inputObject: any, gameProcessed: any)
	if not active or gameProcessed then
		return
	end
	if inputObject.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if UserInputService:GetFocusedTextBox() then
		return
	end
	if api.gui and type(api.gui.isCapturing) == "function" and api.gui.isCapturing() then
		return
	end
	local pressed = inputObject.KeyCode
	if pressed == nil or pressed == Enum.KeyCode.Unknown then
		return
	end
	if pressed == keyFor("Toggle") then
		setEnabled(not api.enabled)
	elseif pressed == keyFor("Gui") then
		if api.gui and type(api.gui.setVisible) == "function" then
			api.gui.setVisible(not api.gui.visible)
		end
	elseif pressed == keyFor("AutoBlock") then
		setAutoBlock(not CONFIG.AutoBlock.Enabled)
	end
end)

getgenv().sigmaandskibidifights_unload = unload

SSF.Main = api
return api
