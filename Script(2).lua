-- Advanced Movement Controller v4 (Roblox Modern System)
-- Features: LinearVelocity, smooth movement, Pathfinding auto-play, anti-stuck, mobile joystick

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local PathfindingService = game:GetService("PathfindingService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local model = workspace:FindFirstChild("edidavid122farm3")
if not model then
	warn("Model not found")
	return
end

local mainPart
for _, p in ipairs(model:GetDescendants()) do
	if p:IsA("BasePart") then
		mainPart = p
		break
	end
end

if not mainPart then
	warn("No BasePart found")
	return
end

-- Setup attachment + LinearVelocity (modern Roblox constraint)
local attachment = mainPart:FindFirstChild("MoveAttachment")
if not attachment then
	attachment = Instance.new("Attachment")
	attachment.Name = "MoveAttachment"
	attachment.Parent = mainPart
end

local lv = mainPart:FindFirstChild("LinearVelocity")
if not lv then
	lv = Instance.new("LinearVelocity")
	lv.Name = "LinearVelocity"
	lv.Attachment0 = attachment
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.MaxForce = math.huge
	lv.VectorVelocity = Vector3.zero
	lv.Parent = mainPart
end

-- GUI cleanup
local pg = player:WaitForChild("PlayerGui")
local old = pg:FindFirstChild("Cobel Scripts GUI")
if old then old:Destroy() end

-- Input state
local keys = {W=false,A=false,S=false,D=false}
local mobileMove = Vector2.zero

UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.W then keys.W = true end
	if input.KeyCode == Enum.KeyCode.A then keys.A = true end
	if input.KeyCode == Enum.KeyCode.S then keys.S = true end
	if input.KeyCode == Enum.KeyCode.D then keys.D = true end
end)

UserInputService.InputEnded:Connect(function(input, gp)
	if gp then return end
	if input.KeyCode == Enum.KeyCode.W then keys.W = false end
	if input.KeyCode == Enum.KeyCode.A then keys.A = false end
	if input.KeyCode == Enum.KeyCode.S then keys.S = false end
	if input.KeyCode == Enum.KeyCode.D then keys.D = false end
end)

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "Cobel Scripts GUI"
gui.ResetOnSpawn = false
gui.Parent = pg

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 360, 0, 260)
frame.Position = UDim2.new(0.3,0,0.3,0)
frame.BackgroundColor3 = Color3.fromRGB(25,25,25)
frame.Active = true
frame.Draggable = true
frame.Parent = gui

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1,0,0,35)
title.BackgroundTransparency = 1
title.Text = "Advanced Controller v4"
title.TextColor3 = Color3.new(1,1,1)
title.Font = Enum.Font.GothamBold
title.TextSize = 18
title.Parent = frame

local speedBox = Instance.new("TextBox")
speedBox.Size = UDim2.new(0.9,0,0,30)
speedBox.Position = UDim2.new(0.05,0,0.2,0)
speedBox.Text = "60"
speedBox.Parent = frame

local manualBtn = Instance.new("TextButton")
manualBtn.Size = UDim2.new(0.9,0,0,35)
manualBtn.Position = UDim2.new(0.05,0,0.4,0)
manualBtn.Text = "Manual: OFF"
manualBtn.Parent = frame

local autoBtn = Instance.new("TextButton")
autoBtn.Size = UDim2.new(0.9,0,0,35)
autoBtn.Position = UDim2.new(0.05,0,0.55,0)
autoBtn.Text = "Auto Play: OFF"
autoBtn.Parent = frame

-- Mobile joystick
local joyBg = Instance.new("Frame")
joyBg.Size = UDim2.new(0,120,0,120)
joyBg.Position = UDim2.new(0,50,1,-170)
joyBg.BackgroundColor3 = Color3.fromRGB(40,40,40)
joyBg.BackgroundTransparency = 0.3
joyBg.Parent = gui

local joyKnob = Instance.new("Frame")
joyKnob.Size = UDim2.new(0,50,0,50)
joyKnob.Position = UDim2.new(0.5,-25,0.5,-25)
joyKnob.BackgroundColor3 = Color3.fromRGB(200,200,200)
joyKnob.Parent = joyBg

local dragging = false

joyKnob.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
		dragging = true
	end
end)

joyKnob.InputEnded:Connect(function()
	dragging = false
	mobileMove = Vector2.zero
	joyKnob.Position = UDim2.new(0.5,-25,0.5,-25)
end)

UserInputService.InputChanged:Connect(function(input)
	if not dragging then return end
	if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then return end

	local delta = Vector2.new(input.Position.X, input.Position.Y)
	local center = Vector2.new(joyBg.AbsolutePosition.X + 60, joyBg.AbsolutePosition.Y + 60)

	local offset = delta - center
	local max = 40

	if offset.Magnitude > max then
		offset = offset.Unit * max
	end

	mobileMove = offset / max
	joyKnob.Position = UDim2.new(0.5 + mobileMove.X*0.5, -25, 0.5 + mobileMove.Y*0.5, -25)
end)

-- State
local manual = false
local auto = false
local path = nil
local pathIndex = 1
local stuckTime = 0
local lastPos = mainPart.Position

manualBtn.MouseButton1Click:Connect(function()
	manual = not manual
	manualBtn.Text = "Manual: " .. (manual and "ON" or "OFF")
	if manual then auto = false autoBtn.Text = "Auto Play: OFF" end
end)

autoBtn.MouseButton1Click:Connect(function()
	auto = not auto

	autoBtn.Text = "Auto Play: " .. (auto and "ON" or "OFF")
	if auto then manual = false manualBtn.Text = "Manual: OFF" end

	if auto then
		local goal = mainPart.Position + Vector3.new(math.random(-30,30),0,math.random(-30,30))
		local p = PathfindingService:CreatePath()
		p:ComputeAsync(mainPart.Position, goal)

		if p.Status == Enum.PathStatus.Success then
			path = p:GetWaypoints()
			pathIndex = 1
		end
	end
end)

local function getMoveVector(speed)
	local move = Vector3.zero
	local cam = camera.CFrame

	local forward = Vector3.new(cam.LookVector.X,0,cam.LookVector.Z)
	local right = Vector3.new(cam.RightVector.X,0,cam.RightVector.Z)

	if forward.Magnitude > 0 then forward = forward.Unit end
	if right.Magnitude > 0 then right = right.Unit end

	-- keyboard
	if keys.W then move += forward end
	if keys.S then move -= forward end
	if keys.D then move += right end
	if keys.A then move -= right end

	-- mobile joystick
	move += Vector3.new(mobileMove.X,0,-mobileMove.Y)

	if move.Magnitude > 0 then
		move = move.Unit * speed
	end

	return move
end

RunService.Heartbeat:Connect(function(dt)
	local speed = math.clamp(tonumber(speedBox.Text) or 60, 0, 500)

	local desired = Vector3.zero

	if auto and path then
		local target = path[pathIndex]
		if target then
			local dir = (target.Position - mainPart.Position)
			if dir.Magnitude < 3 then
				pathIndex += 1
			else
				desired = dir.Unit * speed
			end
		end
	else
		desired = getMoveVector(speed)
	end

	-- anti-stuck
	if (mainPart.Position - lastPos).Magnitude < 0.05 and desired.Magnitude > 0 then
		stuckTime += dt
	else
		stuckTime = 0
	end

	if stuckTime > 1.5 then
		local goal = mainPart.Position + Vector3.new(math.random(-20,20),0,math.random(-20,20))
		local p = PathfindingService:CreatePath()
		p:ComputeAsync(mainPart.Position, goal)
		if p.Status == Enum.PathStatus.Success then
			path = p:GetWaypoints()
			pathIndex = 1
		end
		stuckTime = 0
	end

	lastPos = mainPart.Position

	-- smooth velocity
	local current = lv.VectorVelocity
	lv.VectorVelocity = current:Lerp(desired, 0.15)
end)
