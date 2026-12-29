--!strict
--[[
	BuildCamera: câmera livre dos modos Construir e Expandir.

	PC:  WASD/setas movem • Q/E giram • T/G inclinam • roda do mouse dá zoom •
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

-- Controles do personagem (PlayerModule). Nunca espera: se ainda não
-- existir, o personagem é travado só pela velocidade (ver freeze).
local function getControls(): any
	if controls then
		return controls
	end
	local scripts = player:FindFirstChildOfClass("PlayerScripts")
	local moduleScript = scripts and scripts:FindFirstChild("PlayerModule")
	if moduleScript and moduleScript:IsA("ModuleScript") then
		local ok, module = pcall(require, moduleScript)
		if ok and type(module) == "table" and type((module :: any).GetControls) == "function" then
			controls = (module :: any):GetControls()
		end
	end
	return controls
end

-- Trava/destrava o personagem enquanto a câmera livre está ativa.
local saved: { walk: number, jump: number, jumpHeight: number }? = nil
local function freeze(on: boolean)
	local c = getControls()
	if c then
		pcall(function()
			if on then
				c:Disable()
			else
				c:Enable()
			end
		end)
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if on then
		saved = saved
			or {
				walk = humanoid.WalkSpeed,
				jump = humanoid.JumpPower,
				jumpHeight = humanoid.JumpHeight,
			}
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	elseif saved then
		humanoid.WalkSpeed = saved.walk
		humanoid.JumpPower = saved.jump
		humanoid.JumpHeight = saved.jumpHeight
		saved = nil
	end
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

-- As setas movem a câmera, a não ser que o Construir as use (grupo selecionado).
local arrowsPan = true
function BuildCamera.setArrowsPan(on: boolean)
	arrowsPan = on
end

local function update(dt: number)
	-- Tecla solta fora do jogo (outra janela, painel do Studio, caixa de
	-- texto) não gera InputEnded: confere o estado real a cada quadro, senão
	-- a câmera anda sozinha.
	for key in keys do
		if not UserInputService:IsKeyDown(key) then
			keys[key] = nil
		end
	end
	if rotating and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		rotating = false
	end
	if UserInputService:GetFocusedTextBox() then
		table.clear(keys)
	end
	local move = Vector2.zero
	if keys[Enum.KeyCode.W] or (arrowsPan and keys[Enum.KeyCode.Up]) then
		move += Vector2.new(0, 1)
	end
	if keys[Enum.KeyCode.S] or (arrowsPan and keys[Enum.KeyCode.Down]) then
		move -= Vector2.new(0, 1)
	end
	if keys[Enum.KeyCode.D] or (arrowsPan and keys[Enum.KeyCode.Right]) then
		move += Vector2.new(1, 0)
	end
	if keys[Enum.KeyCode.A] or (arrowsPan and keys[Enum.KeyCode.Left]) then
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
	-- Inclinação: T sobe a câmera (mais de cima), G abaixa.
	if keys[Enum.KeyCode.T] then
		pitch = math.clamp(pitch + dt * 0.9, math.rad(20), math.rad(85))
	end
	if keys[Enum.KeyCode.G] then
		pitch = math.clamp(pitch - dt * 0.9, math.rad(20), math.rad(85))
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
	freeze(true)

	table.insert(connections, RunService.RenderStepped:Connect(update))
	table.insert(
		connections,
		UserInputService.WindowFocusReleased:Connect(function()
			table.clear(keys)
			rotating = false
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, _processed)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				rotating = true
			elseif
				input.UserInputType == Enum.UserInputType.Keyboard
				and not UserInputService:GetFocusedTextBox()
			then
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

-- Leva o olhar até um ponto (Diagnóstico da empresa).
function BuildCamera.lookAt(position: Vector3, from: number)
	focus = position
	focusY = position.Y
	distance = math.clamp(from, MIN_DIST, MAX_DIST)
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
	-- Câmera volta a seguir o personagem antes de qualquer outra coisa.
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	freeze(false)
end

function BuildCamera.isActive(): boolean
	return active
end

return BuildCamera
