-- Server entry point: hands out swords, registers fighters, listens to player
-- input requests, and tells clients what happened so they can show effects.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPack = game:GetService("StarterPack")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)
local CombatService = require(script.Parent.CombatService)
local SwordBuilder = require(script.Parent.SwordBuilder)
local Dummies = require(script.Parent.Dummies)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local CombatRequest = Remotes:WaitForChild("CombatRequest") :: RemoteEvent
local CombatFeedback = Remotes:WaitForChild("CombatFeedback") :: RemoteEvent

-- Everyone spawns with a sword.
local starterSword = SwordBuilder.create()
starterSword.Parent = StarterPack

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	character:WaitForChild("HumanoidRootPart")

	humanoid.MaxHealth = CombatConfig.MaxHealth
	humanoid.Health = CombatConfig.MaxHealth

	CombatService.register(character, player)

	-- Taking the sword away (unequipping) cancels any swing or block.
	character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") and child:GetAttribute("IsSword") then
			CombatService.interrupt(character)
		end
	end)

	-- Equip the sword automatically so new players can fight right away.
	local backpack = player:WaitForChild("Backpack")
	local sword = backpack:FindFirstChild(SwordBuilder.ToolName) or backpack:WaitForChild(SwordBuilder.ToolName, 5)
	if sword and sword:IsA("Tool") and humanoid.Health > 0 and character.Parent then
		humanoid:EquipTool(sword)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacterAdded(player, character)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end

-- Simple spam guard: ignore a player who sends more than this many requests per second.
local MAX_REQUESTS_PER_SECOND = 20
local requestCounts: { [Player]: { count: number, windowStart: number } } = {}

Players.PlayerRemoving:Connect(function(player)
	requestCounts[player] = nil
end)

local function allowRequest(player: Player): boolean
	local now = os.clock()
	local entry = requestCounts[player]
	if not entry or now - entry.windowStart >= 1 then
		entry = { count = 0, windowStart = now }
		requestCounts[player] = entry
	end
	entry.count += 1
	return entry.count <= MAX_REQUESTS_PER_SECOND
end

-- Clients only ever send an action name. Anything else is ignored.
CombatRequest.OnServerEvent:Connect(function(player: Player, action: unknown)
	if typeof(action) ~= "string" or not allowRequest(player) then
		return
	end
	local character = player.Character
	if not character then
		return
	end

	if action == "Swing" then
		CombatService.requestSwing(character)
	elseif action == "BlockStart" then
		CombatService.setBlocking(character, true)
	elseif action == "BlockEnd" then
		CombatService.setBlocking(character, false)
	end
end)

-- Forward combat events to every client for sounds, flashes, hit markers and the kill feed.
CombatService.onCombatEvent(function(kind, data)
	if kind == "Hit" then
		CombatFeedback:FireAllClients("Hit", {
			attacker = data.attacker,
			target = data.target,
			damage = data.damage,
		})
	elseif kind == "Blocked" then
		CombatFeedback:FireAllClients("Blocked", {
			attacker = data.attacker,
			target = data.target,
		})
	elseif kind == "Kill" then
		CombatFeedback:FireAllClients("Kill", {
			victim = data.victim,
			victimName = data.victimName,
			killerName = data.killerName,
		})
	end
end)

Dummies.start()
