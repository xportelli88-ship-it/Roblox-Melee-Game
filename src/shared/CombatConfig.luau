-- All the numbers that shape how combat feels live here.
-- Change a value, save, and Rojo pushes it into Studio. Then press Play to try it.

local CombatConfig = {}

CombatConfig.MaxHealth = 100

-- Walk speeds for each combat state. Roblox's normal walk speed is 16.
CombatConfig.WalkSpeed = {
	Idle = 16,
	Windup = 11,
	Release = 9,
	Recovery = 11,
	Blocking = 8,
	Recoil = 6,
	Flinch = 6,
}

CombatConfig.Swing = {
	Damage = 35, -- three clean hits kill a full-health fighter
	WindupTime = 0.4, -- seconds the attack telegraphs before it can hit
	ReleaseTime = 0.25, -- seconds the blade is "live" and can hit
	RecoveryTime = 0.35, -- seconds after a swing before you can act again
	Range = 7, -- studs from the attacker's body to the target's body
	ArcDegrees = 110, -- width of the cone in front of the attacker that the swing covers
	MaxHeightDifference = 5, -- studs; stops hits on someone far above or below you
}

CombatConfig.Block = {
	ArcDegrees = 120, -- a block only stops hits coming from inside this frontal cone
	AttackerRecoilTime = 0.7, -- a blocked attacker is staggered this long
	CanFeint = true, -- pressing block during a wind-up cancels the swing into a block
}

-- Getting hit while winding up interrupts your swing for this long.
CombatConfig.FlinchTime = 0.35

-- A kill is credited to whoever last hit the victim within this many seconds.
CombatConfig.KillCreditWindow = 15

-- How the sword sits in the hand. Tweak this if the sword looks rotated wrong.
CombatConfig.SwordGrip = CFrame.new(0, 0, 0)

-- Arm poses (rotations added on top of the right shoulder) used by the client visuals.
-- Angles are in degrees: X raises/lowers the arm, Z tilts the sword sideways.
CombatConfig.Poses = {
	Windup = { X = 70, Y = 0, Z = -15 },
	Release = { X = -80, Y = 0, Z = 15 },
	Blocking = { X = 15, Y = 0, Z = 75 },
	Recoil = { X = 95, Y = 0, Z = -35 },
	Flinch = { X = 30, Y = 0, Z = -20 },
}

-- Placeholder sounds that ship with Roblox Studio. Swap in sounds from the
-- Creator Store by pasting "rbxassetid://<number>" here.
CombatConfig.Sounds = {
	Swing = "rbxasset://sounds/swordslash.wav",
	Hit = "rbxasset://sounds/swordlunge.wav",
	Block = "rbxasset://sounds/unsheath.wav",
}

-- Every state a fighter can be in. The server sets it as the "CombatState"
-- attribute on the character so every client can draw it.
CombatConfig.States = {
	Idle = "Idle",
	Windup = "Windup",
	Release = "Release",
	Recovery = "Recovery",
	Blocking = "Blocking",
	Recoil = "Recoil",
	Flinch = "Flinch",
	Dead = "Dead",
}

return CombatConfig
