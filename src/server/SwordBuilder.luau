-- Builds the sword Tool out of plain parts, so the game needs no uploaded models.
-- Swap this for a real sword model later: keep a part named "Handle" and the
-- "IsSword" attribute, and everything else keeps working.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)

local SwordBuilder = {}

SwordBuilder.ToolName = "Sword"

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Massless = true
	part.Anchored = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function attach(handle: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = handle.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = part
	part.Parent = handle.Parent
end

function SwordBuilder.create(): Tool
	local tool = Instance.new("Tool")
	tool.Name = SwordBuilder.ToolName
	tool.ToolTip = "Sword"
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.Grip = CombatConfig.SwordGrip
	tool:SetAttribute("IsSword", true)

	-- The sword is built along the handle's Y axis: pommel below, blade above.
	local handle = makePart("Handle", Vector3.new(0.35, 1.2, 0.35), Color3.fromRGB(92, 58, 36), Enum.Material.Wood)
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	local pommel = makePart("Pommel", Vector3.new(0.5, 0.35, 0.5), Color3.fromRGB(150, 120, 60), Enum.Material.Metal)
	attach(handle, pommel, CFrame.new(0, -0.75, 0))

	local guard = makePart("Guard", Vector3.new(1.6, 0.25, 0.4), Color3.fromRGB(150, 120, 60), Enum.Material.Metal)
	attach(handle, guard, CFrame.new(0, 0.72, 0))

	local bladeLength = 4
	local blade = makePart("Blade", Vector3.new(0.45, bladeLength, 0.12), Color3.fromRGB(200, 205, 212), Enum.Material.Metal)
	attach(handle, blade, CFrame.new(0, 0.85 + bladeLength / 2, 0))

	-- A trail along the blade. The client turns it on during the live part of a swing.
	local base = Instance.new("Attachment")
	base.Name = "TrailBase"
	base.Position = Vector3.new(0, -bladeLength / 2 + 0.3, 0)
	base.Parent = blade

	local tip = Instance.new("Attachment")
	tip.Name = "TrailTip"
	tip.Position = Vector3.new(0, bladeLength / 2, 0)
	tip.Parent = blade

	local trail = Instance.new("Trail")
	trail.Name = "SwingTrail"
	trail.Attachment0 = base
	trail.Attachment1 = tip
	trail.Lifetime = 0.15
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	trail.Transparency = NumberSequence.new(0.3, 1)
	trail.LightEmission = 0.5
	trail.Enabled = false
	trail.Parent = blade

	return tool
end

return SwordBuilder
