--!strict
--[[
	DoorController: portas de vidro automáticas e portas de doca de enrolar. Cada folha marcada com
	"EmpireAutoDoor" desliza para o lado (atributo Slide) quando um jogador ou
	um NPC ("EmpireWalker") chega perto, e fecha depois que todos passam.
	A lâmina da doca (atributo Lift) sobe enrolando quando alguém ou um
	veículo (tag "EmpireVehicle") chega perto; a luz ao lado fica verde.
	O braço da cancela (atributos Hinge e Swing) gira para cima quando chega um
	carro, de jogador ou de cliente (tag "EmpireCustomerCar"), ou alguém a pé.
	Só visual, em cada cliente: as folhas não colidem, então a porta nunca
	prende ninguém e o servidor não gasta nada com isso.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Quality = require(script.Parent.Parent.Quality)
local SoundController = require(script.Parent.SoundController)

local DoorController = {}

local OPEN_RADIUS = 7
local DOCK_RADIUS = 16
local GATE_RADIUS = 18 -- carro; a pé vale OPEN_RADIUS
local GATE_TIME = 0.8
local SIGNAL_OPEN = Color3.fromRGB(60, 210, 90)
local SIGNAL_CLOSED = Color3.fromRGB(220, 50, 40)
local DOCK_TWEEN = TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local CHECK_EVERY = 0.15
local VIEW_RADIUS = 220 -- portas longe da câmera não são animadas
local TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Leaf = {
	part: BasePart,
	closed: CFrame,
	open: CFrame,
	isOpen: boolean,
	closedSize: Vector3?,
	openSize: Vector3?,
	signal: BasePart?,
	hinge: Vector3?, -- cancela: eixo do giro, no espaço da peça
	swing: number?, -- radianos com o braço todo aberto
	angle: number?,
	gate: Vector3?, -- ponto do eixo no mundo
}
local leaves: { [BasePart]: Leaf } = {}

local function add(inst: Instance)
	-- Só portas construídas (não o fantasma do modo Construir).
	if not inst:IsA("BasePart") or leaves[inst] or not inst:FindFirstAncestor("Items") then
		return
	end
	local closed = inst.CFrame
	local lift = inst:GetAttribute("Lift")
	if type(lift) == "number" then
		-- Enrola para cima: encolhe até uma tira junto ao rolo.
		local size = inst.Size
		local left = 0.3
		local signal = inst.Parent and inst.Parent:FindFirstChild("Signal")
		leaves[inst] = {
			part = inst,
			closed = closed,
			open = closed * CFrame.new(0, (size.Y - left) / 2, 0),
			isOpen = false,
			closedSize = size,
			openSize = Vector3.new(size.X, left, size.Z),
			signal = if signal and signal:IsA("BasePart") then signal else nil,
		}
		return
	end
	local hinge = inst:GetAttribute("Hinge")
	local swing = inst:GetAttribute("Swing")
	if typeof(hinge) == "Vector3" and type(swing) == "number" then
		local signal = inst.Parent and inst.Parent:FindFirstChild("Signal")
		leaves[inst] = {
			part = inst,
			closed = closed,
			open = closed,
			isOpen = false,
			signal = if signal and signal:IsA("BasePart") then signal else nil,
			hinge = hinge,
			swing = math.rad(swing),
			angle = 0,
			gate = closed:PointToWorldSpace(hinge),
		}
		return
	end
	local slide = inst:GetAttribute("Slide")
	if type(slide) ~= "number" then
		return
	end
	leaves[inst] = {
		part = inst,
		closed = closed,
		open = closed * CFrame.new(slide, 0, 0),
		isOpen = false,
	}
end

local function walkers(): { Vector3 }
	local list = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	for _, r in CollectionService:GetTagged("EmpireWalker") do
		if r:IsA("BasePart") then
			table.insert(list, r.Position)
		end
	end
	return list
end

local function vehicles(tag: string): { Vector3 }
	local list = {}
	for _, v in CollectionService:GetTagged(tag) do
		if v:IsA("BasePart") then
			table.insert(list, v.Position)
		end
	end
	return list
end

local function near(list: { Vector3 }, at: Vector3, radius: number): boolean
	for _, pos in list do
		if (pos - at).Magnitude < radius then
			return true
		end
	end
	return false
end

-- O braço gira em volta do eixo: um Tween de CFrame cortaria caminho em linha
-- reta e soltaria o braço do totem.
local function swingArm(leaf: Leaf)
	local hinge, swing = leaf.hinge :: Vector3, leaf.swing :: number
	local goal = if leaf.isOpen then swing else 0
	local want = leaf.isOpen
	task.spawn(function()
		while leaf.part.Parent and leaf.isOpen == want and leaf.angle ~= goal do
			local step = RunService.Heartbeat:Wait() * swing / GATE_TIME
			local angle = leaf.angle :: number
			angle = if goal > angle
				then math.min(goal, angle + step)
				else math.max(goal, angle - step)
			leaf.angle = angle
			leaf.part.CFrame = leaf.closed
				* CFrame.new(hinge)
				* CFrame.Angles(0, 0, angle)
				* CFrame.new(-hinge)
		end
	end)
end

local function tick()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local people = walkers()
	local cars = vehicles("EmpireVehicle")
	local clientCars = vehicles("EmpireCustomerCar")
	local chimed: { Vector3 } = {}
	for part, leaf in leaves do
		if not part.Parent then
			leaves[part] = nil
		elseif (leaf.closed.Position - eye).Magnitude < VIEW_RADIUS * Quality.value("distance") then
			local dock = leaf.closedSize ~= nil
			local gate = leaf.gate
			local at = gate or leaf.closed.Position
			local open = near(people, at, if dock then DOCK_RADIUS else OPEN_RADIUS)
			if not open and dock then
				open = near(cars, at, DOCK_RADIUS + 6)
			elseif not open and gate then
				open = near(cars, at, GATE_RADIUS) or near(clientCars, at, GATE_RADIUS)
			end
			if open ~= leaf.isOpen then
				leaf.isOpen = open
				-- Um som por porta (as duas folhas de uma porta dupla tocam uma vez).
				local heard = false
				for _, p in chimed do
					if (p - at).Magnitude < 8 then
						heard = true
						break
					end
				end
				if not heard then
					table.insert(chimed, at)
					SoundController.play("doorSlide", at)
				end
				if gate then
					swingArm(leaf)
					if leaf.signal then
						leaf.signal.Color = if open then SIGNAL_OPEN else SIGNAL_CLOSED
					end
				elseif dock then
					TweenService:Create(part, DOCK_TWEEN, {
						CFrame = if open then leaf.open else leaf.closed,
						Size = if open then leaf.openSize else leaf.closedSize,
					}):Play()
					if leaf.signal then
						leaf.signal.Color = if open then SIGNAL_OPEN else SIGNAL_CLOSED
					end
				else
					TweenService
						:Create(part, TWEEN, { CFrame = if open then leaf.open else leaf.closed })
						:Play()
				end
			end
		end
	end
end

function DoorController.start()
	for _, inst in CollectionService:GetTagged("EmpireAutoDoor") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("EmpireAutoDoor"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("EmpireAutoDoor"):Connect(function(inst)
		if inst:IsA("BasePart") then
			leaves[inst] = nil
		end
	end)
	while true do
		task.wait(CHECK_EVERY)
		tick()
	end
end

return DoorController
