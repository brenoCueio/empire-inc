--!strict
--[[
	BuildCamera: câmera livre dos modos Construir e Expandir.

	Funciona como a câmera do personagem, sem parede que a segure.
	PC:  segurar o botão direito e arrastar gira e inclina • roda dá zoom •
	     WASD/setas ou botão do meio movem • Q/E giram • T/G inclinam.
	Celular: um dedo gira e inclina • dois dedos movem • pinça dá zoom.
	O mouse fica preso enquanto gira: sem isso o Roblox não informa o quanto
	ele andou (Delta zero) e a câmera parece travada.
	O foco fica preso dentro do território do jogador.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Orbit = require(ReplicatedStorage.Shared.Logic.OrbitCamera)

local BuildCamera = {}

local player = Players.LocalPlayer
local active = false
local focus = Vector3.zero
local yaw = math.rad(45)
local pitch = math.rad(35)
local distance = 110
local bounds = { minX = -1, maxX = 1, minZ = -1, maxZ = 1 }
local focusY = 0
local keys: { [Enum.KeyCode]: boolean } = {}
local connections: { RBXScriptConnection } = {}
local rotating = false -- botão direito
local sliding = false -- botão do meio
local controls: any = nil
local pinchStart = 110
local lastTouch = Vector2.zero
local lastFingers = 0

local PAN_SPEED = 1.1 -- studs por segundo por stud de distância
local MIN_PAN = 22 -- studs por segundo com a câmera colada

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
	local mx, mz = Orbit.pan(yaw, dx, dz)
	focus += Vector3.new(mx, 0, mz)
	clampFocus()
end

-- Solta o mouse e esquece os botões (fim do giro, janela perdeu o foco).
local function releaseMouse()
	if rotating or sliding then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
	rotating = false
	sliding = false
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
	if
		(rotating and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
		or (sliding and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton3))
	then
		releaseMouse()
	elseif rotating or sliding then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
	elseif UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		-- Entrou no Construir em primeira pessoa: a trava do centro ficava.
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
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
		local speed = math.max(PAN_SPEED * distance, MIN_PAN) * dt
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
		pitch = Orbit.clampPitch(pitch + dt * 0.9)
	end
	if keys[Enum.KeyCode.G] then
		pitch = Orbit.clampPitch(pitch - dt * 0.9)
	end
	local camera = Workspace.CurrentCamera
	local target = focus + Vector3.new(0, Orbit.HEAD, 0)
	camera.CFrame = CFrame.new(target)
		* CFrame.Angles(0, yaw, 0)
		* CFrame.Angles(-pitch, 0, 0)
		* CFrame.new(0, 0, Orbit.eyeDistance(distance, pitch))
	camera.Focus = CFrame.new(target)
end

-- Começa a controlar a câmera. `b`: limites do foco; `center`: ponto inicial;
-- `startPitch`: inclinação em graus. Parte da direção em que o jogador olhava.
function BuildCamera.enter(
	center: Vector3,
	b: { minX: number, maxX: number, minZ: number, maxZ: number },
	startDistance: number?,
	startPitch: number?
)
	bounds = b
	focus = center
	focusY = center.Y
	distance = startDistance or distance
	pitch = Orbit.clampPitch(math.rad(startPitch or 35))
	clampFocus()
	if active then
		return
	end
	active = true
	local camera = Workspace.CurrentCamera
	local look = camera.CFrame.LookVector
	if math.abs(look.X) + math.abs(look.Z) > 0.05 then
		yaw = Orbit.yawFor(look.X, look.Z)
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	camera.CameraType = Enum.CameraType.Scriptable
	freeze(true)

	table.insert(connections, RunService.RenderStepped:Connect(update))
	table.insert(
		connections,
		UserInputService.WindowFocusReleased:Connect(function()
			table.clear(keys)
			releaseMouse()
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, _processed)
			if input.UserInputType == Enum.UserInputType.MouseButton2 then
				rotating = true
			elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
				sliding = true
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
			if
				input.UserInputType == Enum.UserInputType.MouseButton2
				or input.UserInputType == Enum.UserInputType.MouseButton3
			then
				releaseMouse()
			elseif input.UserInputType == Enum.UserInputType.Keyboard then
				keys[input.KeyCode] = nil
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputChanged:Connect(function(input, processed)
			if input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
				distance = Orbit.wheel(distance, input.Position.Z)
			elseif input.UserInputType == Enum.UserInputType.MouseMovement then
				if rotating then
					yaw, pitch = Orbit.drag(yaw, pitch, input.Delta.X, input.Delta.Y)
				elseif sliding then
					local k = math.max(distance, 20) / 600
					pan(-input.Delta.X * k, input.Delta.Y * k)
				end
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.TouchPan:Connect(function(touches, translation, _, state, processed)
			-- A translação vem somada desde o começo do gesto: usa só o que
			-- mudou, e recomeça quando entra ou sai um dedo.
			local fingers = #touches
			local step = translation - lastTouch
			local fresh = state == Enum.UserInputState.Begin or fingers ~= lastFingers
			lastTouch = translation
			lastFingers = fingers
			if processed or fresh or state ~= Enum.UserInputState.Change then
				return
			end
			if fingers == 1 then
				yaw, pitch = Orbit.drag(yaw, pitch, step.X, step.Y, Orbit.TOUCH_SCALE)
			else
				local k = math.max(distance, 20) / 600
				pan(-step.X * k, step.Y * k)
			end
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
				distance = Orbit.clampDistance(pinchStart / math.max(scale, 0.05))
			end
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
	distance = Orbit.clampDistance(from)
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
	releaseMouse()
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
