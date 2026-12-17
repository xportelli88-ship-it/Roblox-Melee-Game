-- Training dummies so you can test combat alone in Studio.
--   Training Dummy: stands still and takes hits.
--   Blocking Dummy: always blocks and turns to face you. Hit it from behind!
--   Sparring Dummy: swings at you when you get close. Practise blocking it.
-- Each dummy comes back a few seconds after it dies.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CombatService = require(script.Parent.CombatService)
local SwordBuilder = require(script.Parent.SwordBuilder)

local Dummies = {}

local RESPAWN_DELAY = 5
local TURN_RANGE = 25 -- studs: dummies turn toward players inside this range
local SPAR_SWING_RANGE = 6.5
local SPAR_SWING_INTERVAL = 2.2

type DummySpec = {
	name: string,
	position: Vector3,
	color: Color3,
	behavior: "Idle" | "Block" | "Spar",
}

local SPECS: { DummySpec } = {
	{ name = "Training Dummy", position = Vector3.new(-12, 3, -10), color = Color3.fromRGB(196, 160, 110), behavior = "Idle" },
	{ name = "Blocking Dummy", position = Vector3.new(0, 3, -10), color = Color3.fromRGB(90, 120, 190), behavior = "Block" },
	{ name = "Sparring Dummy", position = Vector3.new(12, 3, -10), color = Color3.fromRGB(190, 80, 70), behavior = "Spar" },
}

local folder = Instance.new("Folder")
folder.Name = "Dummies"
folder.Parent = Workspace

local function nearestPlayerRoot(from: Vector3, maxDistance: number): BasePart?
	local best: BasePart? = nil
	local bestDistance = maxDistance
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
			local distance = (root.Position - from).Magnitude
			if distance < bestDistance then
				best = root
				bestDistance = distance
			end
		end
	end
	return best
end

local function faceTowards(root: BasePart, target: Vector3)
	local position = root.Position
	local flatTarget = Vector3.new(target.X, position.Y, target.Z)
	if (flatTarget - position).Magnitude > 0.1 then
		root.CFrame = CFrame.lookAt(position, flatTarget)
	end
end

local spawnDummy -- forward declaration

local function runBehavior(spec: DummySpec, model: Model, humanoid: Humanoid, root: BasePart)
	local lastSwing = 0
	while model.Parent and humanoid.Health > 0 do
		local target = nearestPlayerRoot(root.Position, TURN_RANGE)
		if target and spec.behavior ~= "Idle" then
			faceTowards(root, target.Position)
			if spec.behavior == "Spar" then
				local distance = (target.Position - root.Position).Magnitude
				if distance <= SPAR_SWING_RANGE and os.clock() - lastSwing >= SPAR_SWING_INTERVAL then
					lastSwing = os.clock()
					CombatService.requestSwing(model)
				end
			end
		end
		task.wait(0.1)
	end
end

spawnDummy = function(spec: DummySpec)
	local description = Instance.new("HumanoidDescription")
	description.HeadColor = spec.color
	description.TorsoColor = spec.color
	description.LeftArmColor = spec.color
	description.RightArmColor = spec.color
	description.LeftLegColor = spec.color
	description.RightLegColor = spec.color

	local model = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
	model.Name = spec.name
	local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = model:FindFirstChild("HumanoidRootPart") :: BasePart
	humanoid.DisplayName = spec.name
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.MaxHealth = 100
	humanoid.Health = 100

	model:PivotTo(CFrame.new(spec.position) * CFrame.Angles(0, math.pi, 0))
	model.Parent = folder
	root:SetNetworkOwner(nil) -- the server moves dummies, not a player's computer

	humanoid:EquipTool(SwordBuilder.create())
	CombatService.register(model, nil)

	if spec.behavior == "Block" then
		CombatService.setBlocking(model, true)
	end

	humanoid.Died:Connect(function()
		task.delay(RESPAWN_DELAY, function()
			model:Destroy()
			spawnDummy(spec)
		end)
	end)

	task.spawn(runBehavior, spec, model, humanoid, root)
end

function Dummies.start()
	for _, spec in SPECS do
		task.spawn(spawnDummy, spec)
	end
end

return Dummies
