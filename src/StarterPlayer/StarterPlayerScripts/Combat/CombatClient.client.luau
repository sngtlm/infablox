--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatAnimationController = require(script.Parent.Controllers.CombatAnimationController)
local CombatCameraController = require(script.Parent.Controllers.CombatCameraController)
local CombatHudController = require(script.Parent.Controllers.CombatHudController)
local CombatInputController = require(script.Parent.Controllers.CombatInputController)
local CombatSfxController = require(script.Parent.Controllers.CombatSfxController)
local CombatVfxController = require(script.Parent.Controllers.CombatVfxController)
local LocomotionAnimationController = require(script.Parent.Controllers.LocomotionAnimationController)

local remotesFolder = ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Remotes")
local actionRemote = remotesFolder:WaitForChild("CombatActionRequest") :: RemoteEvent
local stateSyncRemote = remotesFolder:WaitForChild("CombatStateSync") :: RemoteEvent
local vfxBroadcastRemote = remotesFolder:WaitForChild("CombatVfxBroadcast") :: RemoteEvent

CombatCameraController.Start(vfxBroadcastRemote, stateSyncRemote)
CombatHudController.Start(stateSyncRemote)
CombatAnimationController.Start(vfxBroadcastRemote, stateSyncRemote)
LocomotionAnimationController.Start()
CombatSfxController.Start(vfxBroadcastRemote, stateSyncRemote)
CombatVfxController.Start(stateSyncRemote, vfxBroadcastRemote)
CombatInputController.Start(actionRemote, function(origin: Vector3, aimTarget: Vector3)
	CombatVfxController.PlayLocalLightningBolt(origin, aimTarget)
	CombatAnimationController.PlayLocalLightningBolt()
	CombatSfxController.PlayLocalLightningCast(origin)
end)
