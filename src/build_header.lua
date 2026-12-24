local SSF: any = {}
local ipairs: any = ipairs
local pairs: any = pairs
SSF.Version = "1.8.0"
SSF.Name = "SigmaAndSkibidi Fights"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Stats = game:GetService("Stats")
local TeleportService = game:GetService("TeleportService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

SSF.Services = {
	Players = Players,
	RunService = RunService,
	ReplicatedStorage = ReplicatedStorage,
	UserInputService = UserInputService,
	VirtualInputManager = VirtualInputManager,
	TweenService = TweenService,
	HttpService = HttpService,
	Stats = Stats,
	TeleportService = TeleportService,
	Lighting = Lighting,
	Workspace = Workspace,
}

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui", 15)
local Mouse = LocalPlayer:GetMouse()

SSF.LocalPlayer = LocalPlayer
SSF.PlayerGui = PlayerGui
SSF.Mouse = Mouse

SSF.Config = {
	Fights = {
		Enabled = false,
		Moveset = "StrongestHero",
		Style = "Normal",
		UseSkills = true,
		UseCombos = true,
		UseTechs = true,
		UseDashes = true,
		UseSideDashes = true,
		AutoAim = true,
		HumanAim = true,
		GuardApproach = true,
		UseUltimate = false,
		UltimateMode = "Auto",
		UltimateHealth = 0.4,
		UltimateFarMin = 15.0,
		TargetMode = "Auto",
		TargetKey = "",
		TargetLabel = "",
		Aggression = 0.55,
		DashCooldown = 3.0,
		SkillCooldown = 4.0,
		ForwardDashCooldown = 5.0,
		SideDashCooldown = 2.0,
		SkillCooldowns = {
			NormalPunch = 20.0,
			ConsecutivePunches = 15.0,
			Shove = 10.0,
			Uppercut = 20.0,
		},
	},
	AutoBlock = {
		Enabled = false,
		blockM1 = true,
		blockDash = true,
		blockConsecutivePunches = true,
		facingCheck = true,
		autoM1 = true,
		rotate = true,
		rotateMethod = "BodyGyro",
		rescale = 1.0,
		Humanize = true,
		ReactionMin = 0.04,
		ReactionMax = 0.07,
		SlowChance = 0.02,
		SlowExtraMax = 0.05,
		MissChance = 0.0,
		HoldJitter = 0.02,
		CounterDelayMin = 0.03,
		CounterDelayMax = 0.07,
	},
	Brain = {
		Training = false,
		LearningRate = 0.35,
		Exploration = 0.06,
		SaveEvery = 20,
		Humanize = true,
		APMLimit = 480,
		AimStyle = "Human",
		LearnFromMe = false,
		PatternWeight = 0.45,
		LearnEverything = true,
		TrainTypes = {
			sideDashes = true,
			dashes = true,
			combos = true,
			normalPunch = true,
			consecutivePunches = true,
			shove = true,
			uppercut = true,
		},
	},
	Recorder = {
		Enabled = false,
		MaxEvents = 4000,
		MinSamples = 2,
	},
	Keys = {
		Toggle = "E",
		Gui = "RightControl",
		AutoBlock = "B",
	},
	Extras = {
		AutoPersist = true,
		ActiveProfile = "custom",
		OpponentAdaptation = true,
		AdaptStrength = 0.18,
		ComboPractice = false,
		ComboTarget = "m1_chain_3",
		AutoRecover = false,
		RecoverRejoin = false,
		RecoverDelay = 2.5,
		AutoWake = false,
		WakeInterval = 0.55,
		KeybindGuard = true,
	},
}

local CONFIG = SSF.Config

SSF.Defaults = {
	Fights = table.clone(CONFIG.Fights),
	AutoBlock = table.clone(CONFIG.AutoBlock),
	Brain = table.clone(CONFIG.Brain),
	Recorder = table.clone(CONFIG.Recorder),
	Keys = table.clone(CONFIG.Keys),
	Extras = table.clone(CONFIG.Extras),
}
SSF.Defaults.Brain.TrainTypes = table.clone(CONFIG.Brain.TrainTypes)
SSF.Defaults.Brain.SkillCooldowns = nil
SSF.Defaults.Fights.SkillCooldowns = table.clone(CONFIG.Fights.SkillCooldowns)
