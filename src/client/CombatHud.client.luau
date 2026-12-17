-- The on-screen HUD: health bar, combat state, controls, hit markers,
-- kill feed, and the death message while you wait to respawn.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local CombatFeedback = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("CombatFeedback") :: RemoteEvent

local States = CombatConfig.States
local player = Players.LocalPlayer

-- Hide Roblox's built-in health bar; we draw our own.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local STATE_LABELS = {
	[States.Windup] = "Winding up...",
	[States.Release] = "Swing!",
	[States.Recovery] = "Recovering",
	[States.Blocking] = "Blocking",
	[States.Recoil] = "Blocked! Staggered",
	[States.Flinch] = "Interrupted!",
}

local function makeLabel(props: { [string]: any }): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	for key, value in props do
		(label :: any)[key] = value
	end
	return label
end

local gui = Instance.new("ScreenGui")
gui.Name = "CombatHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.Parent = player:WaitForChild("PlayerGui")

-- Health bar (bottom middle)
local healthBack = Instance.new("Frame")
healthBack.Name = "HealthBar"
healthBack.AnchorPoint = Vector2.new(0.5, 1)
healthBack.Position = UDim2.new(0.5, 0, 1, -30)
healthBack.Size = UDim2.fromOffset(320, 24)
healthBack.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
healthBack.BorderSizePixel = 0
healthBack.Parent = gui
Instance.new("UICorner").Parent = healthBack

local healthFill = Instance.new("Frame")
healthFill.Name = "Fill"
healthFill.Size = UDim2.fromScale(1, 1)
healthFill.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
healthFill.BorderSizePixel = 0
healthFill.Parent = healthBack
Instance.new("UICorner").Parent = healthFill

local healthText = makeLabel({
	Size = UDim2.fromScale(1, 1),
	TextSize = 16,
	Text = "100 / 100",
	ZIndex = 2,
	Parent = healthBack,
})

local stateLabel = makeLabel({
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -60),
	Size = UDim2.fromOffset(320, 24),
	TextSize = 18,
	Text = "",
	Parent = gui,
})

-- Controls (top left)
makeLabel({
	Position = UDim2.fromOffset(12, 12),
	Size = UDim2.fromOffset(420, 60),
	TextSize = 14,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Font = Enum.Font.Gotham,
	Text = "Left click: swing\nHold right click or F: block (only stops hits from the front)\nBlock during a wind-up to feint",
	Parent = gui,
})

-- Hit marker (middle of the screen)
local hitMarker = makeLabel({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.42),
	Size = UDim2.fromOffset(300, 40),
	TextSize = 28,
	Text = "",
	Parent = gui,
})

-- Death message
local deathLabel = makeLabel({
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.3),
	Size = UDim2.fromOffset(600, 60),
	TextSize = 36,
	TextColor3 = Color3.fromRGB(255, 80, 80),
	Text = "",
	Parent = gui,
})

-- Kill feed (top right)
local feed = Instance.new("Frame")
feed.Name = "KillFeed"
feed.AnchorPoint = Vector2.new(1, 0)
feed.Position = UDim2.new(1, -12, 0, 12)
feed.Size = UDim2.fromOffset(320, 200)
feed.BackgroundTransparency = 1
feed.Parent = gui
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
feedLayout.Parent = feed

local feedOrder = 0
local function addFeedLine(text: string)
	feedOrder += 1
	local line = makeLabel({
		Size = UDim2.new(1, 0, 0, 22),
		TextSize = 16,
		TextXAlignment = Enum.TextXAlignment.Right,
		Text = text,
		LayoutOrder = feedOrder,
		Parent = feed,
	})
	local lines = {}
	for _, child in feed:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	if #lines > 5 then
		table.sort(lines, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		lines[1]:Destroy()
	end
	task.delay(8, function()
		line:Destroy()
	end)
end

local markerToken = 0
local function showMarker(text: string, color: Color3)
	markerToken += 1
	local token = markerToken
	hitMarker.Text = text
	hitMarker.TextColor3 = color
	task.delay(0.4, function()
		if markerToken == token then
			hitMarker.Text = ""
		end
	end)
end

-- Keep the HUD in sync with the current character.
local characterConnections: { RBXScriptConnection } = {}

local function onCharacterAdded(character: Model)
	for _, connection in characterConnections do
		connection:Disconnect()
	end
	table.clear(characterConnections)
	deathLabel.Text = ""
	stateLabel.Text = ""

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid

	local function updateHealth()
		local maxHealth = math.max(humanoid.MaxHealth, 1)
		local health = math.clamp(humanoid.Health, 0, maxHealth)
		healthFill.Size = UDim2.fromScale(health / maxHealth, 1)
		healthText.Text = string.format("%d / %d", math.ceil(health), maxHealth)
	end
	updateHealth()
	table.insert(characterConnections, humanoid.HealthChanged:Connect(updateHealth))
	table.insert(characterConnections, humanoid:GetPropertyChangedSignal("MaxHealth"):Connect(updateHealth))

	local function updateState()
		local state = character:GetAttribute("CombatState")
		stateLabel.Text = if typeof(state) == "string" then STATE_LABELS[state] or "" else ""
	end
	updateState()
	table.insert(characterConnections, character:GetAttributeChangedSignal("CombatState"):Connect(updateState))
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	task.spawn(onCharacterAdded, player.Character)
end

CombatFeedback.OnClientEvent:Connect(function(kind: string, data: { [string]: any })
	local myCharacter = player.Character

	if kind == "Hit" then
		if myCharacter and data.attacker == myCharacter then
			showMarker("HIT  -" .. tostring(data.damage), Color3.fromRGB(255, 90, 90))
		end
	elseif kind == "Blocked" then
		if myCharacter and data.attacker == myCharacter then
			showMarker("BLOCKED", Color3.fromRGB(200, 200, 255))
		elseif myCharacter and data.target == myCharacter then
			showMarker("You blocked!", Color3.fromRGB(255, 255, 255))
		end
	elseif kind == "Kill" then
		local victimName = tostring(data.victimName)
		if data.killerName then
			addFeedLine(string.format("%s  slew  %s", tostring(data.killerName), victimName))
		else
			addFeedLine(victimName .. " died")
		end

		if myCharacter and data.victim == myCharacter then
			if data.killerName then
				deathLabel.Text = "Slain by " .. tostring(data.killerName)
			else
				deathLabel.Text = "You died"
			end
		end
	end
end)
