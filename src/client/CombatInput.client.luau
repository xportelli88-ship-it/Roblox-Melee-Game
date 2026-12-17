-- Turns your mouse, keyboard, gamepad or touch input into combat requests.
-- The client only says what it wants to do; the server decides what happens.
--
--   Swing: left mouse button, gamepad R2, or the on-screen Swing button
--   Block: hold right mouse button or F, gamepad L2, or the on-screen Block button

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local CombatRequest = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CombatRequest") :: RemoteEvent

local function hasSword(): boolean
	local character = player.Character
	if not character then
		return false
	end
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("IsSword") then
			return true
		end
	end
	return false
end

local function onSwing(_actionName: string, inputState: Enum.UserInputState, _input: InputObject)
	if inputState == Enum.UserInputState.Begin and hasSword() then
		CombatRequest:FireServer("Swing")
	end
	-- Pass lets other scripts (like the camera) still see the input.
	return Enum.ContextActionResult.Pass
end

local function onBlock(_actionName: string, inputState: Enum.UserInputState, _input: InputObject)
	if inputState == Enum.UserInputState.Begin then
		if hasSword() then
			CombatRequest:FireServer("BlockStart")
		end
	elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
		CombatRequest:FireServer("BlockEnd")
	end
	return Enum.ContextActionResult.Pass
end

ContextActionService:BindAction("MeleeSwing", onSwing, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.ButtonR2)
ContextActionService:BindAction(
	"MeleeBlock",
	onBlock,
	true,
	Enum.UserInputType.MouseButton2,
	Enum.KeyCode.F,
	Enum.KeyCode.ButtonL2
)

-- Labels for the on-screen buttons that appear on phones and tablets.
ContextActionService:SetTitle("MeleeSwing", "Swing")
ContextActionService:SetTitle("MeleeBlock", "Block")
