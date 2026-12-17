-- Draws combat for every fighter on your screen: arm poses, the sword trail,
-- sounds, and a flash when someone is hit or blocks.
-- Purely cosmetic. Nothing here affects who gets hit.
--
-- The poses work by rotating the right shoulder joint (R15 characters).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local CombatFeedback = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CombatFeedback") :: RemoteEvent

local States = CombatConfig.States

local baseC0: { [Motor6D]: CFrame } = setmetatable({}, { __mode = "k" }) :: any
local activeTweens: { [Motor6D]: Tween } = setmetatable({}, { __mode = "k" }) :: any
local tracked: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any

local function poseTime(state: string): number
	if state == States.Windup then
		return CombatConfig.Swing.WindupTime * 0.9
	elseif state == States.Release then
		return 0.12
	elseif state == States.Recovery then
		return CombatConfig.Swing.RecoveryTime
	elseif state == States.Recoil or state == States.Flinch then
		return 0.08
	end
	return 0.15
end

local function getShoulder(character: Model): Motor6D?
	local upperArm = character:FindFirstChild("RightUpperArm")
	local shoulder = upperArm and upperArm:FindFirstChild("RightShoulder")
	if shoulder and shoulder:IsA("Motor6D") then
		return shoulder
	end
	return nil
end

local function getSword(character: Model): Tool?
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("IsSword") then
			return child
		end
	end
	return nil
end

local function playSound(soundId: string, parent: Instance?)
	if not parent then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = 0.6
	sound.RollOffMaxDistance = 80
	sound.Parent = parent
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(3, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

local function flash(character: Model, color: Color3)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.FillTransparency = 0.4
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	task.delay(0.15, function()
		highlight:Destroy()
	end)
end

local function applyState(character: Model)
	local state = character:GetAttribute("CombatState")
	if typeof(state) ~= "string" or state == States.Dead then
		return
	end

	local shoulder = getShoulder(character)
	if shoulder then
		local base = baseC0[shoulder]
		if not base then
			base = shoulder.C0
			baseC0[shoulder] = base
		end

		local pose = CombatConfig.Poses[state]
		local goal = base
		if pose then
			goal = base * CFrame.Angles(math.rad(pose.X), math.rad(pose.Y), math.rad(pose.Z))
		end

		local previous = activeTweens[shoulder]
		if previous then
			previous:Cancel()
		end
		local tween = TweenService:Create(
			shoulder,
			TweenInfo.new(poseTime(state), Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ C0 = goal }
		)
		activeTweens[shoulder] = tween
		tween:Play()
	end

	local sword = getSword(character)
	local trail = sword and sword:FindFirstChild("SwingTrail", true)
	if trail and trail:IsA("Trail") then
		trail.Enabled = state == States.Release
	end

	if state == States.Release then
		playSound(CombatConfig.Sounds.Swing, character:FindFirstChild("HumanoidRootPart"))
	end
end

local function track(character: Model)
	if tracked[character] then
		return
	end
	tracked[character] = true
	character:GetAttributeChangedSignal("CombatState"):Connect(function()
		applyState(character)
	end)
	applyState(character)
end

-- Track every player's character.
local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(track)
	if player.Character then
		track(player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- Track the training dummies.
task.spawn(function()
	local dummies = Workspace:WaitForChild("Dummies")
	dummies.ChildAdded:Connect(function(child)
		if child:IsA("Model") then
			track(child)
		end
	end)
	for _, child in dummies:GetChildren() do
		if child:IsA("Model") then
			track(child)
		end
	end
end)

CombatFeedback.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	if kind == "Hit" and typeof(data.target) == "Instance" and data.target:IsA("Model") then
		flash(data.target, Color3.fromRGB(255, 60, 60))
		playSound(CombatConfig.Sounds.Hit, data.target:FindFirstChild("HumanoidRootPart"))
	elseif kind == "Blocked" and typeof(data.target) == "Instance" and data.target:IsA("Model") then
		flash(data.target, Color3.fromRGB(255, 255, 255))
		playSound(CombatConfig.Sounds.Block, data.target:FindFirstChild("HumanoidRootPart"))
	end
end)
