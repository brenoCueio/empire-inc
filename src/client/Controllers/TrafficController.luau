--!strict
--[[
	TrafficController: carros andando nas avenidas (fila 24), só no cliente.

	Decorativo: as peças são locais (não vão pela rede) e a posição sai do
	relógio do servidor (TrafficLogic), igual para todos. Só os carros perto
	da câmera são atualizados; os longe ficam escondidos. Sem colisão: o
	jogador não é atropelado nem empurrado.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)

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
	route: TrafficLogic.Route,
	index: number,
	total: number,
	visible: boolean,
}
local cars: { Car } = {}
local folder: Folder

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
	local n = 0
	for _, car in cars do
		local x, z, dx, dz = TrafficLogic.position(car.route, car.index, car.total, time)
		local near = math.abs(x - focus.X) < VIEW and math.abs(z - focus.Z) < VIEW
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

function TrafficController.start()
	folder = Instance.new("Folder")
	folder.Name = "Traffic"
	folder.Parent = Workspace
	local n = 0
	for _, road in City.ROADS do
		local route = TrafficLogic.route(City.roadPath(road))
		local total = TrafficLogic.count(route)
		for k = 1, total do
			n += 1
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
				route = route,
				index = k,
				total = total,
				visible = false,
			})
		end
	end
	RunService.RenderStepped:Connect(step)
end

return TrafficController
