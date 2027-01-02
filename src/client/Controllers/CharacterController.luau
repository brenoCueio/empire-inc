--!strict
--[[
	CharacterController: correr com SHIFT (ou botão 🏃 no celular) e pose de
	carregar caixa (braços à frente) em qualquer personagem com o atributo
	"Carrying" (o servidor marca quando o jogador pega uma caixa).
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local BuildCamera = require(script.Parent.Parent.UI.BuildCamera)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Parent.UI.Theme)
local SoundController = require(script.Parent.SoundController)

local CharacterController = {}

local WALK, RUN = 16, 26
local CARRY_WALK, CARRY_RUN = 13, 20
local player = Players.LocalPlayer
local running = false
local touchRunning = false

local function apply()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	-- Modo construção trava o personagem (BuildCamera): não mexer.
	if not humanoid or humanoid.SeatPart or BuildCamera.isActive() then
		return
	end
	local carrying = character and character:GetAttribute("Carrying") == true
	local run = running or touchRunning
	humanoid.WalkSpeed = if carrying
		then (if run then CARRY_RUN else CARRY_WALK)
		else (if run then RUN else WALK)
end

local ARMS = CFrame.Angles(math.rad(75), 0, 0)

-- Gestos dos funcionários (atributo Gesture + GestureAt, ver CustomerVisuals.gesture).
local GESTURE_TIME = 1.1
local function gestureArms(gesture: string, age: number): (CFrame?, CFrame?)
	local wave = math.sin(age * math.pi * 4)
	if gesture == "pick" then
		-- Cliente estica o braço até a prateleira e traz o produto à cesta.
		local reach = math.sin(math.min(age / GESTURE_TIME, 1) * math.pi)
		return CFrame.Angles(math.rad(20 + 75 * reach), 0, math.rad(-10 * reach)), nil
	elseif gesture == "scan" then
		-- Passa o item no leitor: braço direito vai e volta na altura do balcão.
		return CFrame.Angles(math.rad(70), 0, math.rad(20 * wave)),
			CFrame.Angles(math.rad(40), 0, 0)
	elseif gesture == "stock" then
		-- Alcança a prateleira com os dois braços.
		local lift = math.rad(110 + 15 * wave)
		return CFrame.Angles(lift, 0, 0), CFrame.Angles(lift, 0, 0)
	elseif gesture == "make" then
		-- Atendente: uma mão segura o copo no balcão, a outra serve por cima.
		return CFrame.Angles(math.rad(75 + 20 * wave), 0, math.rad(-12)),
			CFrame.Angles(math.rad(55), 0, math.rad(14))
	elseif gesture == "serve" then
		-- Entrega: estende o copo ao cliente e volta.
		local reach = math.sin(math.min(age / GESTURE_TIME, 1) * math.pi)
		return CFrame.Angles(math.rad(40 + 50 * reach), 0, 0), nil
	elseif gesture == "wipe" then
		-- Pano em círculos sobre a mesa.
		return CFrame.Angles(
			math.rad(60 + 10 * wave),
			0,
			math.rad(25 * math.cos(age * math.pi * 4))
		),
			nil
	end
	return nil, nil
end
-- Som do gesto dos funcionários (acabamento, rodada 15:40 item 4): um toque
-- por gesto novo, só perto da câmera. O intervalo mínimo de cada som fica no
-- SoundController (Sounds.LIST.gap), então vários ao mesmo tempo não somam.
local GESTURE_SOUND: { [string]: string } = { stock = "boxDrop" }
local GESTURE_HEAR = 40
local heard: { [Instance]: number } = setmetatable({}, { __mode = "k" }) :: any
local function gestureSound(character: Instance, gesture: string, at: number)
	local key = GESTURE_SOUND[gesture]
	if not key or heard[character] == at then
		return
	end
	heard[character] = at
	local root = character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if root and root:IsA("BasePart") and camera then
		if (root.Position - camera.CFrame.Position).Magnitude <= GESTURE_HEAR then
			SoundController.play(key, root.Position)
		end
	end
end

-- Copo de açaí na mão direita: antebraço à frente; sentado, leva à boca de
-- tempos em tempos. Chamado depois da cesta (o copo fica na outra mão).
local SIP_EVERY = 3.2
local function holdCup(character: Instance, now: number, serve: number?)
	local arm = character:FindFirstChild("RightUpperArm")
	local joint = arm and arm:FindFirstChild("RightShoulder") :: Motor6D?
	local fore = character:FindFirstChild("RightLowerArm")
	local elbow = fore and fore:FindFirstChild("RightElbow") :: Motor6D?
	if not joint or not elbow then
		return
	end
	local lift = 0
	if character:GetAttribute("Pose") == "sit" then
		local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		-- Cada cliente no próprio ritmo.
		local seed = if root then (root.Position.X * 0.37 + root.Position.Z * 0.61) % 1 else 0
		local age = (now / SIP_EVERY + seed) % 1
		lift = if age < 0.4 then math.sin(age / 0.4 * math.pi) else 0
	end
	if serve then
		-- Atendente entrega: estende o braço e o copo continua em pé (soma 90°).
		local reach = math.sin(math.min(serve / GESTURE_TIME, 1) * math.pi)
		joint.Transform = CFrame.Angles(math.rad(20 + 50 * reach), 0, 0)
		elbow.Transform = CFrame.Angles(math.rad(70 - 50 * reach), 0, 0)
		return
	end
	joint.Transform = CFrame.Angles(math.rad(20 + 30 * lift), 0, 0)
	elbow.Transform = CFrame.Angles(math.rad(70 + 35 * lift), 0, 0)
end

local function pose()
	local models: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(models, p.Character)
		end
	end
	-- Funcionários NPC carregando caixa também seguram com os dois braços.
	for _, root in CollectionService:GetTagged("EmpireWalker") do
		if root.Parent then
			table.insert(models, root.Parent)
		end
	end
	local now = workspace:GetServerTimeNow()
	for _, character in models do
		local gesture = character:GetAttribute("Gesture")
		local at = character:GetAttribute("GestureAt")
		local age = if type(at) == "number" then now - at else math.huge
		if type(gesture) == "string" and age >= 0 and age < GESTURE_TIME then
			if
				character:FindFirstChildOfClass("Humanoid")
				and not Players:GetPlayerFromCharacter(character :: Model)
			then
				gestureSound(character, gesture, at :: number)
			end
			local right, left = gestureArms(gesture, age)
			local arms: { [string]: CFrame? } = { RightUpperArm = right, LeftUpperArm = left }
			for name, angle in arms do
				local arm = character:FindFirstChild(name)
				local joint = arm
					and arm:FindFirstChild(
						if name == "RightUpperArm" then "RightShoulder" else "LeftShoulder"
					) :: Motor6D?
				if joint and angle then
					joint.Transform = angle
				end
			end
		elseif
			type(character:GetAttribute("Basket")) == "string"
			or type(character:GetAttribute("Bag")) == "string"
		then
			-- Cliente com cesta ou sacola: braço esquerdo parado ao lado do
			-- corpo, segurando a alça (a cesta é soldada ao corpo).
			local arm = character:FindFirstChild("LeftUpperArm")
			local joint = arm and arm:FindFirstChild("LeftShoulder") :: Motor6D?
			if joint then
				joint.Transform = CFrame.identity
			end
			local fore = character:FindFirstChild("LeftLowerArm")
			local elbow = fore and fore:FindFirstChild("LeftElbow") :: Motor6D?
			if elbow then
				elbow.Transform = CFrame.identity
			end
		elseif character:GetAttribute("Carrying") == true then
			for _, name in { "RightUpperArm", "LeftUpperArm" } do
				local arm = character:FindFirstChild(name)
				local joint = arm
					and arm:FindFirstChild(
						if name == "RightUpperArm" then "RightShoulder" else "LeftShoulder"
					) :: Motor6D?
				if joint then
					joint.Transform = ARMS
				end
			end
		end
		local serving = gesture == "serve" and age >= 0 and age < GESTURE_TIME
		if gesture == nil or age >= GESTURE_TIME or serving then
			if type(character:GetAttribute("Cup")) == "string" then
				holdCup(character, now, if serving then age else nil)
			end
		end
	end
end

-- Falas dos NPCs (atributos Say/SayProduct/SayAt, ver CustomerVisuals.say):
-- balão sobre a cabeça por SAY_TIME, no idioma de quem olha.
local SAY_TIME = 4
local bubbles: { [Instance]: number } = {}
local function sayBubbles()
	local now = workspace:GetServerTimeNow()
	for _, root in CollectionService:GetTagged("EmpireWalker") do
		local model = root.Parent
		local at = model and model:GetAttribute("SayAt")
		if model and type(at) == "number" and bubbles[model] ~= at and now - at < SAY_TIME then
			bubbles[model] = at
			local head = model:FindFirstChild("Head") :: BasePart?
			local key = model:GetAttribute("Say")
			if head and type(key) == "string" then
				local old = head:FindFirstChild("EmpireSay")
				if old then
					old:Destroy()
				end
				local product = model:GetAttribute("SayProduct")
				local locale = ClientState.locale()
				local name = if type(product) == "string" and product ~= ""
					then Strings.get(`product.{product}`, locale)
					else ""
				local gui = Instance.new("BillboardGui")
				gui.Name = "EmpireSay"
				gui.Size = UDim2.fromOffset(190, 40)
				gui.StudsOffset = Vector3.new(0, 2.4, 0)
				gui.MaxDistance = 60
				gui.AlwaysOnTop = false
				local label = Theme.label(gui, "Text", 14, Theme.fonts.bold)
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 0.15
				label.BackgroundColor3 = Color3.new(1, 1, 1)
				label.TextColor3 = Color3.fromRGB(30, 30, 36)
				label.TextWrapped = true
				label.TextXAlignment = Enum.TextXAlignment.Center
				local n = model:GetAttribute("SayN")
				label.Text = Strings.get(
					key,
					locale,
					{ name = name, n = if type(n) == "number" then n else 0 }
				)
				Theme.corner(label, 10)
				gui.Parent = head
				task.delay(SAY_TIME, function()
					if gui.Parent then
						gui:Destroy()
					end
				end)
			end
		end
	end
	for model in bubbles do
		if not model.Parent then
			bubbles[model] = nil
		end
	end
end

local function touchButton()
	if not UserInputService.TouchEnabled then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireRun"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	local b = Theme.button(gui, "Run", Theme.colors.panelLight)
	b.AnchorPoint = Vector2.new(1, 1)
	b.Position = UDim2.new(1, -110, 1, -150)
	b.Size = UDim2.fromOffset(64, 64)
	b.Text = "🏃"
	b.TextSize = 28
	Theme.corner(b, 32)
	b.Activated:Connect(function()
		touchRunning = not touchRunning
		b.BackgroundColor3 = if touchRunning then Theme.colors.gold else Theme.colors.panelLight
		apply()
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
end

function CharacterController.init() end

function CharacterController.start()
	UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			running = true
			apply()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
			running = false
			apply()
		end
	end)
	RunService.Stepped:Connect(pose)
	-- Pega mudanças do servidor (carregar/soltar caixa, novo personagem).
	task.spawn(function()
		while true do
			task.wait(0.3)
			apply()
			sayBubbles()
		end
	end)
	touchButton()
end

return CharacterController
