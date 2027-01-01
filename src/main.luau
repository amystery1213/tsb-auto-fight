-- Main wiring
local active: any = true
local hotkeyConnection: any = nil

local previousUnload: any = getgenv().sigmaandskibidifights_unload
if type(previousUnload) == "function" then
	pcall(previousUnload)
end
local legacyBlock: any = getgenv().M1AutoBlock
if type(legacyBlock) == "table" and type(legacyBlock.stop) == "function" then
	pcall(legacyBlock.stop)
end
for _, guiName in ipairs({"SigmaAndSkibidiFightsGui", "SigmaAndSkibidiGui", "SigmaAndShibiGui", "SkibidiAndSigmaGui"}) do
	local stale: any = PlayerGui:FindFirstChild(guiName)
	if stale then
		stale:Destroy()
	end
end

local humanize: any = SSF.Humanize
local world: any = SSF.World
local input: any = SSF.Input
local recorder: any = SSF.Recorder
local autoBlock: any = SSF.AutoBlock
local brain: any = SSF.Brain
local extras: any = SSF.Extras
local guiModule: any = SSF.Gui

local keyByName: any = {}
for _, item in ipairs(Enum.KeyCode:GetEnumItems()) do
	keyByName[item.Name] = item
end

local keyFor: any

keyFor = function(bindingName: any)
	local value: any = CONFIG.Keys[bindingName]
	if type(value) == "string" then
		return keyByName[value] or keyByName[value:upper()] or keyByName[value:lower()]
	end
	return nil
end

local api: any = {
	version = SSF.Version,
	name = SSF.Name,
	config = CONFIG,
	humanize = humanize,
	world = world,
	input = input,
	recorder = recorder,
	autoblock = autoBlock,
	brain = brain,
	extras = extras,
	enabled = false,
	gui = nil,
}

local refreshGui: any

refreshGui = function()
	if api.gui and type(api.gui.refresh) == "function" then
		pcall(api.gui.refresh)
	end
end

local setEnabled: any

setEnabled = function(enabled: any)
	if not active then
		return false
	end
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

local setAutoBlock: any

setAutoBlock = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	CONFIG.AutoBlock.Enabled = enabled
	if autoBlock and type(autoBlock.setEnabled) == "function" then
		pcall(autoBlock.setEnabled, enabled)
	end
	refreshGui()
	return enabled
end

local setTraining: any

setTraining = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	if brain and type(brain.setTraining) == "function" then
		pcall(brain.setTraining, enabled)
	end
	refreshGui()
	return enabled
end

local setRecorder: any

setRecorder = function(enabled: any)
	if not active then
		return false
	end
	enabled = enabled == true
	if recorder and type(recorder.setEnabled) == "function" then
		pcall(recorder.setEnabled, enabled)
	elseif CONFIG.Recorder ~= nil then
		CONFIG.Recorder.Enabled = enabled
	end
	if CONFIG.Brain ~= nil then
		CONFIG.Brain.LearnFromMe = enabled
	end
	refreshGui()
	return enabled
end

local clearRecording: any

clearRecording = function()
	if not active then
		return false
	end
	if recorder and type(recorder.clear) == "function" then
		local ok, cleared = pcall(recorder.clear)
		refreshGui()
		return ok and cleared == true
	end
	refreshGui()
	return false
end

local setTargetMode: any

setTargetMode = function(mode: any, key: any, label: any)
	if not active then
		return false
	end
	local targetMode: any = mode == "Target" and "Target" or "Auto"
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

local setUltimate: any

setUltimate = function(enabled: any, mode: any)
	if not active then
		return CONFIG.Fights.UseUltimate == true, CONFIG.Fights.UltimateMode or "Auto"
	end
	local on: any = nil
	if enabled ~= nil then
		on = enabled == true
	end
	local selected: any = nil
	if mode == "Auto" or mode == "Recover" or mode == "Counter" then
		selected = mode
	end
	if brain and type(brain.setUltimate) == "function" then
		local ok, resOn, resMode = pcall(brain.setUltimate, on, selected)
		if ok then
			refreshGui()
			return resOn == true, resMode
		end
	end
	if on ~= nil then
		CONFIG.Fights.UseUltimate = on
	end
	if selected ~= nil then
		CONFIG.Fights.UltimateMode = selected
	end
	refreshGui()
	return CONFIG.Fights.UseUltimate == true, CONFIG.Fights.UltimateMode or "Auto"
end

local saveBrain: any

saveBrain = function()
	if not active then
		return false
	end
	if brain and type(brain.save) == "function" then
		local ok, saved = pcall(brain.save)
		return ok and saved == true
	end
	return false
end

local resetBrain: any

resetBrain = function()
	if not active then
		return false
	end
	local cleared: any = false
	if brain and type(brain.resetLearning) == "function" then
		local ok, result = pcall(brain.resetLearning)
		cleared = ok and result == true
	end
	refreshGui()
	return cleared
end

local callExtras: any

callExtras = function(name: any, ...: any)
	if not active or extras == nil or type(extras[name]) ~= "function" then
		return false
	end
	local ok, value = pcall(extras[name], ...)
	return ok and value == true
end

local exportBrain: any

exportBrain = function()
	if not active or extras == nil or type(extras.exportBrain) ~= "function" then
		return false
	end
	local ok, success = pcall(extras.exportBrain)
	refreshGui()
	return ok and success == true
end

local importBrain: any

importBrain = function(mode: any)
	if not active or extras == nil or type(extras.importBrain) ~= "function" then
		return false
	end
	local ok, success = pcall(extras.importBrain, mode)
	refreshGui()
	return ok and success == true
end

local unload: any

unload = function()
	if not active then
		return true
	end
	active = false
	api.enabled = false
	if hotkeyConnection then
		hotkeyConnection:Disconnect()
		hotkeyConnection = nil
	end
	if extras and type(extras.stop) == "function" then
		pcall(extras.stop)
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
	CONFIG.Brain.LearnFromMe = false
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
api.setUltimate = setUltimate
api.setAutoTarget = function()
	return setTargetMode("Auto")
end
api.saveBrain = saveBrain
api.resetBrain = resetBrain
api.exportBrain = exportBrain
api.importBrain = importBrain
api.applyProfile = function(id: any)
	if not active or extras == nil or type(extras.applyProfile) ~= "function" then
		return false
	end
	local ok, success = pcall(extras.applyProfile, id)
	refreshGui()
	return ok and success == true
end
api.saveConfig = function()
	return callExtras("saveConfig")
end
api.resetConfig = function()
	return callExtras("resetPreferences")
end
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
CONFIG.Brain.Training = false
CONFIG.Brain.LearnFromMe = false
if recorder and type(recorder.setEnabled) == "function" then
	pcall(recorder.setEnabled, false)
end
if brain and type(brain.setEnabled) == "function" then
	pcall(brain.setEnabled, false)
end
if autoBlock and type(autoBlock.setEnabled) == "function" then
	pcall(autoBlock.setEnabled, false)
end
if extras and type(extras.start) == "function" then
	pcall(extras.start)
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
	local pressed: any = inputObject.KeyCode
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
