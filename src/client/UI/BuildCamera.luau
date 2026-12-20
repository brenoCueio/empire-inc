--!strict
--[[
	BuildCamera: câmera livre dos modos Construir e Expandir.

	PC:  WASD/setas movem • Q/E giram • roda do mouse dá zoom •
	     botão direito arrastando gira e inclina.
	Celular: arrastar com um dedo move • pinça dá zoom • girar com dois dedos gira.
	O foco fica preso dentro do território do jogador.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local BuildCamera = {}

local player = Players.LocalPlayer
local active = false
local focus = Vector3.zero
local yaw = math.rad(45)
local pitch = math.rad(55)
local distance = 110
local bounds = { minX = -1, maxX = 1, minZ = -1, maxZ = 1 }
local focusY = 0
local keys: { [Enum.KeyCode]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local rotating = false
local controls: any = nil
local pinchStart = 110

local MIN_DIST, MAX_DIST = 25, 420
local PAN_SPEED = 1.1 -- studs por segundo por stud de distância

local function getControls(): any
	if controls then
		return controls
	end
	local ok, module = pcall(function()
		local scripts = player:WaitForChild("PlayerScripts")
		return require(scripts:WaitForChild("PlayerModule") :: ModuleScript) :: any
	end)
	if ok and module then
		controls = module:GetControls()
	end
	return controls
end

local function clampFocus()
	focus = Vector3.new(
		math.clamp(focus.X, bounds.minX, bounds.maxX),
		focusY,
		math.clamp(focus.Z, bounds.minZ, bounds.maxZ)
	)
end

local function pan(dx: number, dz: number)
	-- dx/dz em studs, relativos à direção da câmera
	local forward = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	local right = Vector3.new(math.cos(yaw), 0, -math.sin(yaw))
	focus += right * dx + forward * dz
	clampFocus()
end

local function update(dt: number)
	local move = Vector2.zero
	if keys[Enum.KeyCode.W] or keys[Enum.KeyCode.Up] then
		move += Vector2.new(0, 1)
	end
	if keys[Enum.KeyCode.S] or keys[Enum.KeyCode.Down] then
		move -= Vector2.new(0, 1)
	end
	if keys[Enum.KeyCode.D] or keys[Enum.KeyCode.Right] then
		move += Vector2.new(1, 0)
	end
	if keys[Enum.KeyCode.A] or keys[Enum.KeyCode.Left] then
		move -= Vector2.new(1, 0)
	end
	if move.Magnitude > 0 then
		local speed = PAN_SPEED * distance * dt
		pan(move.X * speed, move.Y * speed)
	end
	if keys[Enum.KeyCode.Q] then
		yaw += dt * 1.6
	end
	if keys[Enum.KeyCode.E] then
		yaw -= dt * 1.6
	end
	local camera = Workspace.CurrentCamera
	local cf = CFrame.new(focus)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(-pitch, 0, 0)
		* CFrame.new(0, 0, distance)
	camera.CFrame = cf
	camera.Focus = CFrame.new(focus)
end

-- Começa a controlar a câmera. `b`: limites do foco; `center`: ponto inicial.
function BuildCamera.enter(
	center: Vector3,
	b: { minX: number, maxX: number, minZ: number, maxZ: number },
	startDistance: number?
)
	bounds = b
	focus = center
	focusY = center.Y
	distance = startDistance or distance
	clampFocus()
	if active then
		return
	end
	active = true
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local c = getControls()
	if c then
		c:Disable()
	end

	table.insert(connections, RunService.RenderStepped:Connect(update))
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				rotating = true
			elseif input.UserInputType == Enum.UserInputType.Keyboard and not processed then
				keys[input.KeyCode] = true
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				rotating = false
			elseif input.UserInputType == Enum.UserInputType.Keyboard then
				keys[input.KeyCode] = nil
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input, processed)
			if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
				distance = math.clamp(distance * (1 - input.Position.Z * 0.12), MIN_DIST, MAX_DIST)
			elseif input.UserInputType == Enum.UserInputType.MouseMovement and rotating then
				yaw -= input.Delta.X * 0.006
				pitch = math.clamp(pitch + input.Delta.Y * 0.004, math.rad(20), math.rad(85))
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.TouchPan:Connect(function(touches, translation, _, state, processed)
			if processed or #touches ~= 1 or state ~= Enum.UserInputState.Change then
				return
			end
			local k = distance / 600
			pan(-translation.X * k, translation.Y * k)
		end)
	)
	table.insert(
		connections,
		UserInputService.TouchPinch:Connect(function(_, scale, _, state, processed)
			if processed then
				return
			end
			if state == Enum.UserInputState.Begin then
				pinchStart = distance
			elseif state == Enum.UserInputState.Change then
				distance = math.clamp(pinchStart / math.max(scale, 0.05), MIN_DIST, MAX_DIST)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.TouchRotate:Connect(function(_, rotation, _, state, processed)
			if processed or state ~= Enum.UserInputState.Change then
				return
			end
			yaw -= math.rad(rotation) * 0.05
		end)
	)
end

function BuildCamera.setFocusHeight(y: number)
	focusY = y
	clampFocus()
end

function BuildCamera.exit()
	if not active then
		return
	end
	active = false
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	table.clear(keys)
	rotating = false
	local c = getControls()
	if c then
		c:Enable()
	end
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
end

function BuildCamera.isActive(): boolean
	return active
end

return BuildCamera
