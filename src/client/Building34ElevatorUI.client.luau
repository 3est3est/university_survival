--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotes = ReplicatedStorage:WaitForChild("Building34Remotes")
local openSelectorRemote = remotes:WaitForChild("OpenFloorSelector") :: RemoteEvent
local selectFloorRemote = remotes:WaitForChild("SelectFloor") :: RemoteEvent

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "Building34ElevatorUI"
screenGui.ResetOnSpawn = false
screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
screenGui.Enabled = false
screenGui.Parent = playerGui

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.fromOffset(260, 310)
panel.Position = UDim2.fromScale(0.5, 0.5)
panel.AnchorPoint = Vector2.new(0.5, 0.5)
panel.BackgroundColor3 = Color3.fromRGB(28, 32, 38)
panel.BackgroundTransparency = 0.08
panel.Active = true
panel.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = panel

local stroke = Instance.new("UIStroke")
stroke.Color = Color3.fromRGB(90, 100, 115)
stroke.Thickness = 1.5
stroke.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -44, 0, 42)
title.Position = UDim2.fromOffset(14, 4)
title.BackgroundTransparency = 1
title.Text = "เลือกชั้นลิฟต์ (1–9)"
title.TextColor3 = Color3.fromRGB(240, 244, 248)
title.Font = Enum.Font.GothamBold
title.TextSize = 18
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(32, 32)
closeBtn.Position = UDim2.new(1, -38, 0, 8)
closeBtn.BackgroundColor3 = Color3.fromRGB(60, 66, 76)
closeBtn.Text = "X"
closeBtn.TextColor3 = Color3.fromRGB(235, 235, 240)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 14
closeBtn.Parent = panel

local closeCorner = Instance.new("UICorner")
closeCorner.CornerRadius = UDim.new(0, 8)
closeCorner.Parent = closeBtn

local gridHolder = Instance.new("Frame")
gridHolder.Size = UDim2.new(1, -24, 1, -60)
gridHolder.Position = UDim2.fromOffset(12, 48)
gridHolder.BackgroundTransparency = 1
gridHolder.Parent = panel

local grid = Instance.new("UIGridLayout")
grid.CellSize = UDim2.fromOffset(72, 72)
grid.CellPadding = UDim2.fromOffset(10, 10)
grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
grid.VerticalAlignment = Enum.VerticalAlignment.Center
grid.SortOrder = Enum.SortOrder.LayoutOrder
grid.Parent = gridHolder

local activeElevator: Model? = nil
local floorButtons: { [number]: TextButton } = {}

for f = 9, 1, -1 do
	local btn = Instance.new("TextButton")
	btn.Name = "Floor_" .. f
	btn.LayoutOrder = 10 - f
	btn.BackgroundColor3 = Color3.fromRGB(52, 60, 72)
	btn.Text = tostring(f)
	btn.TextColor3 = Color3.fromRGB(245, 248, 252)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 22
	btn.Parent = gridHolder

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 10)
	btnCorner.Parent = btn

	btn.Activated:Connect(function()
		if activeElevator then
			selectFloorRemote:FireServer(activeElevator, f)
		end
		screenGui.Enabled = false
	end)

	floorButtons[f] = btn
end

closeBtn.Activated:Connect(function()
	screenGui.Enabled = false
end)

openSelectorRemote.OnClientEvent:Connect(function(elevModel: unknown, currentFloor: unknown)
	if typeof(elevModel) ~= "Instance" or not elevModel:IsA("Model") then
		return
	end
	activeElevator = elevModel
	local cur = if typeof(currentFloor) == "number" then currentFloor else 1
	for f, btn in pairs(floorButtons) do
		if f == cur then
			btn.BackgroundColor3 = Color3.fromRGB(70, 145, 225)
		else
			btn.BackgroundColor3 = Color3.fromRGB(52, 60, 72)
		end
	end
	screenGui.Enabled = true
end)
