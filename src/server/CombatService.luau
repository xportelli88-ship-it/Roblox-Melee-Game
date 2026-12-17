-- The server's combat brain. Every fighter (player or dummy) is registered here.
--
-- The server owns all combat state and decides every hit. Clients only send
-- what they want to do ("Swing", "BlockStart", "BlockEnd"); they never say who
-- they hit or how much damage to deal, so exploiters can't fake hits.
--
-- A swing goes: Windup -> Release (blade is live, hits are checked) -> Recovery -> Idle.
-- A blocked swing sends the attacker into Recoil. A hit during Windup causes a Flinch.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatConfig = require(ReplicatedStorage.Shared.CombatConfig)

local States = CombatConfig.States

export type Combatant = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	player: Player?,
	state: string,
	stateToken: number,
	blockHeld: boolean,
	hitThisSwing: { [Model]: boolean },
	lastAttacker: Model?,
	lastHitTime: number,
	connections: { RBXScriptConnection },
}

local CombatService = {}

local combatants: { [Model]: Combatant } = {}
local listeners: { (kind: string, data: { [string]: any }) -> () } = {}

local swingCos = math.cos(math.rad(CombatConfig.Swing.ArcDegrees / 2))
local blockCos = math.cos(math.rad(CombatConfig.Block.ArcDegrees / 2))

-- Tell anyone listening (the server Main script) that something happened.
local function emit(kind: string, data: { [string]: any })
	for _, listener in listeners do
		task.spawn(listener, kind, data)
	end
end

function CombatService.onCombatEvent(listener: (kind: string, data: { [string]: any }) -> ())
	table.insert(listeners, listener)
end

local function hasSwordEquipped(character: Model): boolean
	for _, child in character:GetChildren() do
		if child:IsA("Tool") and child:GetAttribute("IsSword") then
			return true
		end
	end
	return false
end

local function isAlive(c: Combatant): boolean
	return c.state ~= States.Dead and c.humanoid.Health > 0 and c.character.Parent ~= nil
end

-- Is `targetPosition` inside the cone in front of `root`, using flat (horizontal) directions?
local function isInFront(root: BasePart, targetPosition: Vector3, minCos: number): boolean
	local offset = targetPosition - root.Position
	local flatOffset = Vector3.new(offset.X, 0, offset.Z)
	if flatOffset.Magnitude < 0.05 then
		return true
	end
	local look = root.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	if flatLook.Magnitude < 0.05 then
		return true
	end
	return flatLook.Unit:Dot(flatOffset.Unit) >= minCos
end

local setState -- forward declaration

-- What a fighter goes back to when an action ends.
local function restingState(c: Combatant): string
	if c.blockHeld and hasSwordEquipped(c.character) then
		return States.Blocking
	end
	return States.Idle
end

-- Change state. If `duration` is given, `nextState` (or the resting state) follows automatically,
-- unless something else changed the state first.
setState = function(c: Combatant, state: string, duration: number?, nextState: string?)
	c.state = state
	c.stateToken += 1
	c.character:SetAttribute("CombatState", state)

	local speed = CombatConfig.WalkSpeed[state]
	if speed and c.humanoid.Health > 0 then
		c.humanoid.WalkSpeed = speed
	end

	if state == States.Release then
		table.clear(c.hitThisSwing)
	end

	if duration then
		local token = c.stateToken
		task.delay(duration, function()
			if combatants[c.character] ~= c or c.stateToken ~= token or not isAlive(c) then
				return
			end
			if nextState then
				if nextState == States.Release then
					setState(c, States.Release, CombatConfig.Swing.ReleaseTime, States.Recovery)
				elseif nextState == States.Recovery then
					setState(c, States.Recovery, CombatConfig.Swing.RecoveryTime)
				else
					setState(c, nextState)
				end
			else
				setState(c, restingState(c))
			end
		end)
	end
end

local function displayName(character: Model): string
	local player = Players:GetPlayerFromCharacter(character)
	if player then
		return player.DisplayName
	end
	return character.Name
end

-- Register a character so it can fight. Call once per spawned character.
function CombatService.register(character: Model, player: Player?): Combatant?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		warn("[Combat] Can't register", character:GetFullName(), "- missing Humanoid or HumanoidRootPart")
		return nil
	end

	local c: Combatant = {
		character = character,
		humanoid = humanoid,
		root = root,
		player = player,
		state = States.Idle,
		stateToken = 0,
		blockHeld = false,
		hitThisSwing = {},
		lastAttacker = nil,
		lastHitTime = 0,
		connections = {},
	}
	combatants[character] = c
	setState(c, States.Idle)

	table.insert(
		c.connections,
		humanoid.Died:Connect(function()
			setState(c, States.Dead)
			local killer = c.lastAttacker
			if killer and os.clock() - c.lastHitTime > CombatConfig.KillCreditWindow then
				killer = nil
			end
			emit("Kill", {
				victim = character,
				victimName = displayName(character),
				killer = killer,
				killerName = if killer then displayName(killer) else nil,
			})
		end)
	)

	table.insert(
		c.connections,
		character.AncestryChanged:Connect(function()
			if not character:IsDescendantOf(Workspace) then
				CombatService.unregister(character)
			end
		end)
	)

	return c
end

function CombatService.unregister(character: Model)
	local c = combatants[character]
	if not c then
		return
	end
	combatants[character] = nil
	c.stateToken += 1
	for _, connection in c.connections do
		connection:Disconnect()
	end
end

function CombatService.get(character: Model): Combatant?
	return combatants[character]
end

-- Ask to start a swing. Ignored unless the fighter is free to attack.
function CombatService.requestSwing(character: Model)
	local c = combatants[character]
	if not c or not isAlive(c) or not hasSwordEquipped(character) then
		return
	end
	if c.state ~= States.Idle and c.state ~= States.Blocking then
		return
	end
	setState(c, States.Windup, CombatConfig.Swing.WindupTime, States.Release)
end

-- Hold or release block.
function CombatService.setBlocking(character: Model, held: boolean)
	local c = combatants[character]
	if not c or not isAlive(c) then
		return
	end
	c.blockHeld = held

	if held then
		if not hasSwordEquipped(character) then
			return
		end
		-- Blocking during a wind-up is a feint: it cancels the swing.
		local canFeint = c.state == States.Windup and CombatConfig.Block.CanFeint
		if c.state == States.Idle or canFeint then
			setState(c, States.Blocking)
		end
	elseif c.state == States.Blocking then
		setState(c, States.Idle)
	end
end

-- Drop whatever the fighter is doing (for example when the sword is unequipped).
function CombatService.interrupt(character: Model)
	local c = combatants[character]
	if not c or not isAlive(c) then
		return
	end
	c.blockHeld = false
	if c.state ~= States.Idle then
		setState(c, States.Idle)
	end
end

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude

-- True if a wall or other solid object is between the two fighters.
local function isObstructed(attacker: Combatant, target: Combatant): boolean
	raycastParams.FilterDescendantsInstances = { attacker.character, target.character }
	local from = attacker.root.Position
	local result = Workspace:Raycast(from, target.root.Position - from, raycastParams)
	return result ~= nil and result.Instance.CanCollide
end

local function canHit(attacker: Combatant, target: Combatant): boolean
	if target == attacker or not isAlive(target) or attacker.hitThisSwing[target.character] then
		return false
	end
	local offset = target.root.Position - attacker.root.Position
	if math.abs(offset.Y) > CombatConfig.Swing.MaxHeightDifference then
		return false
	end
	if Vector3.new(offset.X, 0, offset.Z).Magnitude > CombatConfig.Swing.Range then
		return false
	end
	if not isInFront(attacker.root, target.root.Position, swingCos) then
		return false
	end
	return not isObstructed(attacker, target)
end

local function resolveHit(attacker: Combatant, target: Combatant)
	attacker.hitThisSwing[target.character] = true

	-- Spawn protection: no damage while the target has a force field.
	if target.character:FindFirstChildOfClass("ForceField") then
		return
	end

	local blocked = target.state == States.Blocking and isInFront(target.root, attacker.root.Position, blockCos)
	if blocked then
		setState(attacker, States.Recoil, CombatConfig.Block.AttackerRecoilTime)
		emit("Blocked", { attacker = attacker.character, target = target.character })
		return
	end

	local damage = CombatConfig.Swing.Damage
	target.lastAttacker = attacker.character
	target.lastHitTime = os.clock()

	if target.state == States.Windup then
		setState(target, States.Flinch, CombatConfig.FlinchTime)
	end

	target.humanoid:TakeDamage(damage)
	emit("Hit", { attacker = attacker.character, target = target.character, damage = damage })
end

-- Every physics step, check live swings against every other fighter.
RunService.Heartbeat:Connect(function()
	for _, attacker in combatants do
		if attacker.state ~= States.Release then
			continue
		end
		if not isAlive(attacker) then
			continue
		end
		if not hasSwordEquipped(attacker.character) then
			CombatService.interrupt(attacker.character)
			continue
		end
		for _, target in combatants do
			if attacker.state ~= States.Release then
				break -- the swing was blocked and ended
			end
			if canHit(attacker, target) then
				resolveHit(attacker, target)
			end
		end
	end
end)

return CombatService
