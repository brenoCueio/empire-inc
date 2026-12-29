--!strict
--[[
	VehicleController: dirigir a picape (V0.3b) e os avisos de carga/descarga.

	Dirigir: enquanto o jogador está no banco do motorista da PRÓPRIA picape,
	o cliente (dono da rede) lê acelerador e direção do VehicleSeat (teclado,
	controle ou analógico do celular) e ajusta a velocidade no plano e o giro.
	O servidor só confere posições quando o jogador carrega ou descarrega.

	Avisos (ProximityPrompt criados pelo servidor):
	- "EmpireLoad" no pátio do centro de distribuição: abre o painel no modo picape.
	- "EmpireUnload" na caçamba: descarrega na doca (só aparece para o dono).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")

local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Net = require(script.Parent.Parent.Net)
local SupplyController = require(script.Parent.SupplyController)
local SoundController = require(script.Parent.SoundController)

local VehicleController = {}

local player = Players.LocalPlayer
local speed = 0
local lastSeat: Instance? = nil

-- Sons da direção (só quem dirige ouve; motor muda de tom com a velocidade).
local engine: Sound? = nil
local beeper: Sound? = nil
local wasBraking = false

local function stopSounds()
	if engine then
		engine:Destroy()
		engine = nil
	end
	if beeper then
		beeper:Destroy()
		beeper = nil
	end
	wasBraking = false
end

local function driveSounds(chassis: BasePart, maxSpeed: number, braking: boolean)
	if not engine or engine.Parent ~= chassis then
		stopSounds()
		engine = SoundController.attach("engine", chassis, true)
		if engine then
			engine:Play()
		end
	end
	local ratio = math.clamp(math.abs(speed) / maxSpeed, 0, 1)
	if engine then
		engine.PlaybackSpeed = 0.8 + 0.7 * ratio
	end
	-- Freada forte: um chiado só quando começa a frear em boa velocidade.
	if braking and not wasBraking and ratio > 0.4 then
		SoundController.play("brake", chassis.Position)
	end
	wasBraking = braking
	-- Bipe de ré enquanto anda para trás.
	if speed < -1 and not beeper then
		beeper = SoundController.attach("reverse", chassis, true)
		if beeper then
			beeper:Play()
		end
	elseif speed >= -1 and beeper then
		beeper:Destroy()
		beeper = nil
	end
end

local function approach(current: number, target: number, step: number): number
	if current < target then
		return math.min(current + step, target)
	end
	return math.max(current - step, target)
end

local function drive(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat or not seat:IsA("VehicleSeat") or seat:GetAttribute("Owner") ~= player.UserId then
		lastSeat = nil
		if engine then
			stopSounds()
		end
		return
	end
	if seat ~= lastSeat then
		lastSeat = seat
		speed = 0
	end
	local chassis = seat.Parent and seat.Parent:FindFirstChild("Chassis") :: BasePart?
	local move = chassis and chassis:FindFirstChild("Move") :: LinearVelocity?
	local turn = chassis and chassis:FindFirstChild("Turn") :: AngularVelocity?
	if not chassis or not move or not turn then
		return
	end
	local PICKUP = Vehicles.get(seat.Parent and seat.Parent:GetAttribute("VehicleId"))
		or Vehicles.PICKUP
	local throttle = seat.ThrottleFloat
	local steer = seat.SteerFloat
	local target = if throttle > 0
		then PICKUP.maxSpeed * throttle
		elseif throttle < 0 then PICKUP.reverseSpeed * throttle
		else 0
	-- Freia mais forte do que acelera (sentido contrário ou soltou o acelerador).
	local braking = target == 0 or (speed > 0 and target < 0) or (speed < 0 and target > 0)
	speed = approach(speed, target, PICKUP.accel * dt * (if braking then 2 else 1))
	local look = chassis.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude > 0.01 then
		forward = forward.Unit
	end
	move.PlaneVelocity = Vector2.new(forward.X * speed, forward.Z * speed)
	-- Só gira andando; em ré o volante inverte, como num carro.
	local factor = math.clamp(speed / (PICKUP.maxSpeed * 0.35), -1, 1)
	turn.AngularVelocity = Vector3.new(0, -steer * PICKUP.turnRate * factor, 0)
	driveSounds(chassis, PICKUP.maxSpeed, braking and math.abs(speed) > 1)
end

local function label(prompt: ProximityPrompt)
	if prompt.Name == "EmpireUnload" then
		-- Texto: PromptController. Só o dono vê o aviso da própria picape.
		if prompt:GetAttribute("Owner") ~= player.UserId then
			prompt.Enabled = false
		end
	end
end

function VehicleController.init() end

-- Efeito de carga: caixa nova "cai" na caçamba (cresce com um quique) com
-- som de caixa; descarga toca o som de pegar. Só visual, neste cliente.
local POP = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local watchedCargo: { [Instance]: boolean } = {}
local function watchCargo(chassis: Instance)
	local model = chassis.Parent
	if not model or watchedCargo[model] then
		return
	end
	watchedCargo[model] = true
	local last: number = (model:GetAttribute("Cargo") :: number?) or 0
	local conn = model:GetAttributeChangedSignal("Cargo"):Connect(function()
		local now: number = (model:GetAttribute("Cargo") :: number?) or 0
		local at = if chassis:IsA("BasePart") then chassis.Position else nil
		if now > last then
			SoundController.play("boxDrop", at)
			for n = last + 1, now do
				local crate = model:FindFirstChild(`Crate{n}`)
				if crate and crate:IsA("BasePart") then
					-- Tamanho real guardado na 1ª vez (outro efeito pode estar no meio).
					local full = crate:GetAttribute("FullSize")
					local size = if typeof(full) == "Vector3" then full else crate.Size
					crate:SetAttribute("FullSize", size)
					crate.Size = size * 0.3
					task.delay((n - last - 1) * 0.06, function()
						TweenService:Create(crate, POP, { Size = size }):Play()
					end)
				end
			end
		elseif now < last then
			SoundController.play("boxPick", at)
		end
		last = now
	end)
	model.Destroying:Connect(function()
		conn:Disconnect()
		watchedCargo[model] = nil
	end)
end

function VehicleController.start()
	for _, c in CollectionService:GetTagged("EmpireVehicle") do
		watchCargo(c)
	end
	CollectionService:GetInstanceAddedSignal("EmpireVehicle"):Connect(watchCargo)
	RunService.RenderStepped:Connect(drive)
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		label(prompt)
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt)
		if prompt.Name == "EmpireLoad" then
			SupplyController.openPickup()
		elseif prompt.Name == "EmpireUnload" and prompt:GetAttribute("Owner") == player.UserId then
			Net.fire("UnloadCargo")
		end
	end)
end

return VehicleController
