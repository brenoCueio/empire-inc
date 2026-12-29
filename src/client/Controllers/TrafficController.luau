--!strict
--[[
	TrafficController: carros andando nas avenidas (fila 24), só no cliente.

	Decorativo: as peças são locais (não vão pela rede). A partida sai do
	relógio do servidor (TrafficLogic) e os semáforos também, iguais para
	todos; os carros são simulados aqui (param no vermelho, mantêm distância).
	Só os carros perto da câmera são desenhados; os longe ficam escondidos.
	Sem colisão: o jogador não é atropelado nem empurrado.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)
local Quality = require(script.Parent.Parent.Quality)

local TrafficController = {}

local VIEW = 700 -- studs: além disso o carro some e não é calculado
local COLORS = {
	Color3.fromRGB(220, 60, 60),
	Color3.fromRGB(60, 120, 220),
	Color3.fromRGB(240, 240, 240),
	Color3.fromRGB(40, 40, 44),
	Color3.fromRGB(250, 200, 60),
	Color3.fromRGB(90, 160, 90),
	Color3.fromRGB(150, 150, 160),
}

type Car = {
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	state: TrafficLogic.Car,
	route: TrafficLogic.Route,
	visible: boolean,
}
local cars: { Car } = {}
local folder: Folder
local sim: TrafficLogic.Sim
local lastTime = 0

type Lamp = {
	parts: { [string]: BasePart },
	crossing: TrafficLogic.Crossing,
	side: number,
	shown: string,
}
local lamps: { Lamp } = {}
local LAMP_ON = {
	red = Color3.fromRGB(255, 50, 40),
	yellow = Color3.fromRGB(255, 190, 40),
	green = Color3.fromRGB(60, 230, 90),
}
local LAMP_OFF = Color3.fromRGB(40, 40, 40)

local function part(
	model: Model,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CFrame = offset
	p.Parent = model
	return p
end

local function buildCar(n: number): Model
	local model = Instance.new("Model")
	model.Name = `TrafficCar{n}`
	local color = COLORS[(n - 1) % #COLORS + 1]
	local body = part(model, "Body", Vector3.new(6, 2.4, 13), CFrame.new(0, 2, 0), color)
	model.PrimaryPart = body
	part(
		model,
		"Cabin",
		Vector3.new(5.4, 2, 6.5),
		CFrame.new(0, 4.1, 0.6),
		Color3.fromRGB(150, 200, 230),
		Enum.Material.Glass
	)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local wheel = part(
			model,
			"Wheel",
			Vector3.new(1, 2.2, 2.2),
			CFrame.new(c[1] * 2.9, 1.1, c[2] * 4.2),
			Color3.fromRGB(24, 24, 24)
		) :: Part
		wheel.Shape = Enum.PartType.Cylinder
	end
	for _, s in { -1, 1 } do
		part(
			model,
			"Headlight",
			Vector3.new(1, 0.5, 0.2),
			CFrame.new(s * 2.2, 2.4, -6.55),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
		part(
			model,
			"Taillight",
			Vector3.new(1, 0.5, 0.2),
			CFrame.new(s * 2.2, 2.4, 6.55),
			Color3.fromRGB(200, 30, 30),
			Enum.Material.Neon
		)
	end
	return model
end

-- Um único BulkMoveTo por quadro para todos os carros visíveis (antes eram
-- 40 PivotTo por quadro): menos trabalho na thread principal.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local function step()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local focus = camera.CFrame.Position
	local time = Workspace:GetServerTimeNow()
	-- Passo limitado: depois de uma pausa longa (aba minimizada) não salta.
	local dt = math.clamp(time - lastTime, 0, 0.1)
	lastTime = time
	TrafficLogic.stepCars(sim, time, dt)
	for _, lamp in lamps do
		local light = TrafficLogic.signal(lamp.crossing, lamp.side, time)
		if light ~= lamp.shown then
			lamp.shown = light
			for name, p in lamp.parts do
				local on = name == light
				p.Color = if on then LAMP_ON[name] else LAMP_OFF
				p.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
		end
	end
	local n = 0
	local view = VIEW * Quality.value("distance")
	for _, car in cars do
		local x, z, dx, dz = TrafficLogic.at(car.route, car.state.u)
		local near = math.abs(x - focus.X) < view and math.abs(z - focus.Z) < view
		if near then
			local pos = Vector3.new(x, City.GROUND_Y, z)
			local pivot = CFrame.lookAt(pos, pos + Vector3.new(dx, 0, dz))
			for k, p in car.parts do
				n += 1
				moveParts[n] = p
				moveFrames[n] = pivot * car.offsets[k]
			end
			if not car.visible then
				car.model.Parent = folder
				car.visible = true
			end
		elseif car.visible then
			car.model.Parent = nil
			car.visible = false
		end
	end
	for k = #moveParts, n + 1, -1 do
		moveParts[k] = nil
		moveFrames[k] = nil
	end
	if n > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function TrafficController.init() end

-- Poste com 3 luzes na faixa de retenção, do lado direito da via, virado
-- para quem chega.
local function buildSignal(
	route: TrafficLogic.Route,
	gateU: number,
	crossing: TrafficLogic.Crossing,
	side: number
)
	local stopU = gateU - TrafficLogic.BOX - TrafficLogic.CAR / 2
	local x, z, dx, dz = TrafficLogic.at(route, stopU)
	local edge = City.ROAD_WIDTH / 2 - TrafficLogic.LANE + 1.5
	local px, pz = x - dz * edge, z + dx * edge
	local base = CFrame.lookAt(
		Vector3.new(px, City.GROUND_Y, pz),
		Vector3.new(px - dx, City.GROUND_Y, pz - dz)
	)
	local model = Instance.new("Model")
	model.Name = `Semaforo{crossing.id}_{side}`
	local dark = Color3.fromRGB(35, 37, 40)
	part(
		model,
		"Pole",
		Vector3.new(0.5, 11, 0.5),
		base * CFrame.new(0, 5.5, 0),
		dark,
		Enum.Material.Metal
	)
	part(
		model,
		"Head",
		Vector3.new(1.4, 3.6, 1),
		base * CFrame.new(0, 12.6, 0),
		dark,
		Enum.Material.Metal
	)
	local parts = {}
	for k, name in { "red", "yellow", "green" } do
		local lampPart = part(
			model,
			name,
			Vector3.new(0.8, 0.8, 0.2),
			base * CFrame.new(0, 13.8 - (k - 1) * 1.15, -0.55),
			LAMP_OFF
		)
		parts[name] = lampPart
	end
	model.Parent = folder
	table.insert(lamps, { parts = parts, crossing = crossing, side = side, shown = "" })
end

function TrafficController.start()
	folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = Workspace
	local routes = {}
	for _, road in City.ROADS do
		table.insert(routes, TrafficLogic.route(City.roadPath(road)))
	end
	lastTime = Workspace:GetServerTimeNow()
	sim = TrafficLogic.newSim(routes, lastTime)
	for n, state in sim.cars do
		local model = buildCar(n)
		-- Peças e posição de cada uma em relação ao centro do carro.
		local parts, offsets = {}, {}
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") then
				table.insert(parts, d)
				table.insert(offsets, d.CFrame)
			end
		end
		table.insert(cars, {
			model = model,
			parts = parts,
			offsets = offsets,
			state = state,
			route = routes[state.route],
			visible = false,
		})
	end
	for r, gates in sim.gates do
		for _, g in gates do
			buildSignal(routes[r], g.u, sim.crossings[g.crossing], g.side)
		end
	end
	RunService.RenderStepped:Connect(step)
end

return TrafficController
