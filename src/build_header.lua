local SSF: any = {}
local ipairs: any = ipairs
local pairs: any = pairs
SSF.Version = "1.3.0"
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
		Moveset = "HeroHunter",
		Style = "Normal",
		UseSkills = true,
		UseCombos = true,
		UseTechs = true,
		UseDashes = true,
		UseSideDashes = true,
		AutoAim = true,
		HumanAim = true,
		GuardApproach = true,
		TargetMode = "Auto",
		TargetKey = "",
		TargetLabel = "",
		Aggression = 0.55,
		DashCooldown = 3.0,
		SkillCooldown = 4.0,
		ForwardDashCooldown = 5.0,
		SideDashCooldown = 2.0,
		SkillCooldowns = {
			FlowingWater = 17.0,
			LethalWhirlwind = 20.0,
			HuntersGrasp = 15.0,
			PreysPeril = 17.0,
		},
	},
	AutoBlock = {
		Enabled = false,
		blockM1 = true,
		blockDash = true,
		blockConsecutivePunches = true,
		blockLethalWhirlwindStream = true,
		blockBindingCloth = true,
		facingCheck = true,
		autoM1 = true,
		rotate = true,
		rotateMethod = "BodyGyro",
		rescale = 1.0,
		Humanize = true,
		ReactionMin = 0.14,
		ReactionMax = 0.24,
		SlowChance = 0.08,
		SlowExtraMax = 0.12,
		MissChance = 0.03,
		HoldJitter = 0.035,
		CounterDelayMin = 0.08,
		CounterDelayMax = 0.16,
	},
	Brain = {
		Training = false,
		LearningRate = 0.35,
		Exploration = 0.06,
		SaveEvery = 20,
		Humanize = true,
		APMLimit = 320,
		AimStyle = "Human",
		LearnFromMe = false,
		PatternWeight = 0.45,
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
}

local CONFIG = SSF.Config

SSF.Defaults = {
	Fights = table.clone(CONFIG.Fights),
	AutoBlock = table.clone(CONFIG.AutoBlock),
	Brain = table.clone(CONFIG.Brain),
	Recorder = table.clone(CONFIG.Recorder),
	Keys = table.clone(CONFIG.Keys),
}
