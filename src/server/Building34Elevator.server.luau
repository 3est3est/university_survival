--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FLOOR_HEIGHT = 16
local MIN_FLOOR = 1
local MAX_FLOOR = 9
local SECONDS_PER_FLOOR = 1.0
local DOOR_SLIDE_OFFSET = 4.3
local DOOR_SLIDE_TIME = 0.35
local SELECT_COOLDOWN = 0.4
local MAX_USE_DISTANCE = 22

local remotesFolder = ReplicatedStorage:FindFirstChild("Building34Remotes") :: Folder?
if not remotesFolder then
	local folder = Instance.new("Folder")
	folder.Name = "Building34Remotes"
	folder.Parent = ReplicatedStorage
	remotesFolder = folder
end

local function getOrCreateRemote(name: string): RemoteEvent
	local existing = (remotesFolder :: Folder):FindFirstChild(name)
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
	return remote
end

local openSelectorRemote = getOrCreateRemote("OpenFloorSelector")
local selectFloorRemote = getOrCreateRemote("SelectFloor")

local lastRequest: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(player: Player)
	lastRequest[player] = nil
end)

local function tweenDoors(elevModel: Model, open: boolean)
	local cab = elevModel:FindFirstChild("Cab")
	if not cab then
		return
	end
	local doorL = cab:FindFirstChild("CabDoorL") :: BasePart?
	local doorR = cab:FindFirstChild("CabDoorR") :: BasePart?
	if not doorL or not doorR then
		return
	end

	local currentlyOpen = (elevModel:GetAttribute("DoorsOpen") :: boolean?) or false
	if currentlyOpen == open then
		return
	end

	local baseZL = doorL:GetAttribute("ClosedZ") :: number?
	local baseZR = doorR:GetAttribute("ClosedZ") :: number?
	if not baseZL then
		baseZL = doorL.Position.Z
		doorL:SetAttribute("ClosedZ", baseZL)
	end
	if not baseZR then
		baseZR = doorR.Position.Z
		doorR:SetAttribute("ClosedZ", baseZR)
	end

	local startOffset = if currentlyOpen then DOOR_SLIDE_OFFSET else 0
	local endOffset = if open then DOOR_SLIDE_OFFSET else 0
	local elapsed = 0

	while elapsed < DOOR_SLIDE_TIME do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		local alpha = math.clamp(elapsed / DOOR_SLIDE_TIME, 0, 1)
		local eased = alpha * alpha * (3 - 2 * alpha)
		local off = startOffset + (endOffset - startOffset) * eased
		doorL.Position = Vector3.new(doorL.Position.X, doorL.Position.Y, (baseZL :: number) - off)
		doorR.Position = Vector3.new(doorR.Position.X, doorR.Position.Y, (baseZR :: number) + off)
	end

	elevModel:SetAttribute("DoorsOpen", open)
end

local function updatePanelText(elevModel: Model, floorNum: number)
	local cab = elevModel:FindFirstChild("Cab")
	if not cab then
		return
	end
	local panel = cab:FindFirstChild("ControlPanel")
	if not panel then
		return
	end
	local prompt = panel:FindFirstChildWhichIsA("ProximityPrompt")
	if prompt then
		prompt.ObjectText = "ชั้นปัจจุบัน: " .. tostring(floorNum)
	end
end

local function moveToFloor(elevModel: Model, targetFloor: number)
	local clamped = math.clamp(math.floor(targetFloor + 0.5), MIN_FLOOR, MAX_FLOOR)
	local currentFloor = (elevModel:GetAttribute("CurrentFloor") :: number?) or 1
	local isMoving = (elevModel:GetAttribute("IsMoving") :: boolean?) or false

	if isMoving then
		return
	end

	if clamped == currentFloor then
		elevModel:SetAttribute("IsMoving", true)
		tweenDoors(elevModel, true)
		elevModel:SetAttribute("IsMoving", false)
		return
	end

	local cab = elevModel:FindFirstChild("Cab")
	if not cab or not cab:IsA("Model") then
		return
	end

	elevModel:SetAttribute("IsMoving", true)
	tweenDoors(elevModel, false)

	local startPivot = cab:GetPivot()
	local totalDeltaY = (clamped - currentFloor) * FLOOR_HEIGHT
	local duration = math.max(0.8, math.abs(clamped - currentFloor) * SECONDS_PER_FLOOR)
	local elapsed = 0

	while elapsed < duration do
		local dt = RunService.Heartbeat:Wait()
		elapsed += dt
		local alpha = math.clamp(elapsed / duration, 0, 1)
		local eased = alpha * alpha * (3 - 2 * alpha)
		cab:PivotTo(startPivot + Vector3.new(0, totalDeltaY * eased, 0))
	end

	elevModel:SetAttribute("CurrentFloor", clamped)
	updatePanelText(elevModel, clamped)
	tweenDoors(elevModel, true)
	elevModel:SetAttribute("IsMoving", false)
end

local function setupElevator(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local elevModel = instance

	local currentFloor = (elevModel:GetAttribute("CurrentFloor") :: number?) or 1
	updatePanelText(elevModel, currentFloor)

	for _, desc in ipairs(elevModel:GetDescendants()) do
		if desc:IsA("ProximityPrompt") then
			if desc.Name == "CallPrompt" and desc.Parent then
				local targetFloor = desc.Parent:GetAttribute("TargetFloor")
				if typeof(targetFloor) == "number" then
					desc.Triggered:Connect(function()
						task.spawn(moveToFloor, elevModel, targetFloor)
					end)
				end
			elseif desc.Name == "SelectPrompt" then
				desc.Triggered:Connect(function(player: Player)
					local cur = (elevModel:GetAttribute("CurrentFloor") :: number?) or 1
					openSelectorRemote:FireClient(player, elevModel, cur)
				end)
			end
		end
	end
end

selectFloorRemote.OnServerEvent:Connect(function(player: Player, elevArg: unknown, floorArg: unknown)
	local now = Workspace:GetServerTimeNow()
	if now - (lastRequest[player] or -math.huge) < SELECT_COOLDOWN then
		return
	end
	lastRequest[player] = now

	if typeof(elevArg) ~= "Instance" or not elevArg:IsA("Model") then
		return
	end
	if not CollectionService:HasTag(elevArg, "Building34Elevator") then
		return
	end
	if typeof(floorArg) ~= "number" or floorArg ~= floorArg or floorArg % 1 ~= 0 then
		return
	end
	if floorArg < MIN_FLOOR or floorArg > MAX_FLOOR then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local cab = elevArg:FindFirstChild("Cab")
	local cabFloor = cab and cab:FindFirstChild("CabFloor")
	if not root or not root:IsA("BasePart") or not cabFloor or not cabFloor:IsA("BasePart") then
		return
	end
	if (root.Position - cabFloor.Position).Magnitude > MAX_USE_DISTANCE then
		return
	end

	task.spawn(moveToFloor, elevArg, floorArg)
end)

local function setupDoor(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local doorModel = instance
	local prompt = doorModel:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end

	local closedPivot = doorModel:GetPivot()
	local swingDir = (doorModel:GetAttribute("SwingDir") :: number?) or 1
	local isMoving = false

	prompt.Triggered:Connect(function()
		if isMoving then
			return
		end
		isMoving = true
		local isOpen = (doorModel:GetAttribute("IsOpen") :: boolean?) or false
		local targetOpen = not isOpen
		local openAngle = math.rad(90 * swingDir)
		local startAngle = if isOpen then openAngle else 0
		local endAngle = if targetOpen then openAngle else 0
		local duration = 0.35
		local elapsed = 0

		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function(dt: number)
			elapsed += dt
			local alpha = math.clamp(elapsed / duration, 0, 1)
			local eased = alpha * alpha * (3 - 2 * alpha)
			local angle = startAngle + (endAngle - startAngle) * eased
			doorModel:PivotTo(closedPivot * CFrame.Angles(0, angle, 0))

			if alpha >= 1 then
				conn:Disconnect()
				doorModel:SetAttribute("IsOpen", targetOpen)
				prompt.ActionText = if targetOpen then "ปิดประตู (Close)" else "เปิดประตู (Open)"
				isMoving = false
			end
		end)
	end)
end

local function setupCurtain(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local curtainModel = instance
	local curtainL = curtainModel:FindFirstChild("Curtain_L") :: BasePart?
	local curtainR = curtainModel:FindFirstChild("Curtain_R") :: BasePart?
	local prompt = curtainModel:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not curtainL or not curtainR or not prompt then
		return
	end

	local closedPosL = curtainL.Position
	local closedPosR = curtainR.Position
	local closedSizeL = curtainL.Size
	local closedSizeR = curtainR.Size
	local openPosL = (curtainL:GetAttribute("OpenPos") :: Vector3?) or closedPosL
	local openPosR = (curtainR:GetAttribute("OpenPos") :: Vector3?) or closedPosR
	local openSizeL = (curtainL:GetAttribute("OpenSize") :: Vector3?) or closedSizeL
	local openSizeR = (curtainR:GetAttribute("OpenSize") :: Vector3?) or closedSizeR
	local isMoving = false

	prompt.Triggered:Connect(function()
		if isMoving then
			return
		end
		isMoving = true
		local isOpen = (curtainModel:GetAttribute("IsOpen") :: boolean?) or false
		local targetOpen = not isOpen
		local duration = 0.35
		local elapsed = 0

		local sPosL = if isOpen then openPosL else closedPosL
		local ePosL = if targetOpen then openPosL else closedPosL
		local sPosR = if isOpen then openPosR else closedPosR
		local ePosR = if targetOpen then openPosR else closedPosR

		local sSzL = if isOpen then openSizeL else closedSizeL
		local eSzL = if targetOpen then openSizeL else closedSizeL
		local sSzR = if isOpen then openSizeR else closedSizeR
		local eSzR = if targetOpen then openSizeR else closedSizeR

		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function(dt: number)
			elapsed += dt
			local alpha = math.clamp(elapsed / duration, 0, 1)
			local eased = alpha * alpha * (3 - 2 * alpha)
			curtainL.Position = sPosL:Lerp(ePosL, eased)
			curtainR.Position = sPosR:Lerp(ePosR, eased)
			curtainL.Size = sSzL:Lerp(eSzL, eased)
			curtainR.Size = sSzR:Lerp(eSzR, eased)

			if alpha >= 1 then
				conn:Disconnect()
				curtainModel:SetAttribute("IsOpen", targetOpen)
				prompt.ActionText = if targetOpen then "ปิดผ้าม่าน (Close)" else "เปิดผ้าม่าน (Open)"
				isMoving = false
			end
		end)
	end)
end

for _, inst in ipairs(CollectionService:GetTagged("Building34Elevator")) do
	setupElevator(inst)
end
CollectionService:GetInstanceAddedSignal("Building34Elevator"):Connect(setupElevator)

for _, inst in ipairs(CollectionService:GetTagged("Building34Door")) do
	setupDoor(inst)
end
CollectionService:GetInstanceAddedSignal("Building34Door"):Connect(setupDoor)

for _, inst in ipairs(CollectionService:GetTagged("Building34Curtain")) do
	setupCurtain(inst)
end
CollectionService:GetInstanceAddedSignal("Building34Curtain"):Connect(setupCurtain)
