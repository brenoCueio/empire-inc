--!strict
--[[
	DeliveryController: caminhão do fornecedor e motoristas na rua (V50).

	Cada pedido a caminho vira um veículo que sai do centro de distribuição,
	segue pelas ruas, encosta na doca quando o prazo termina e vai embora. A
	posição é só conta do relógio (RoadRoute.vehicleAt): não gasta rede nem
	muda a entrega, que é do servidor. Cada jogador vê os próprios pedidos,
	também no mapa.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AssetLibrary = require(ReplicatedStorage.Shared.Build.AssetLibrary)
local City = require(ReplicatedStorage.Shared.Config.City)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local RoadRoute = require(ReplicatedStorage.Shared.Logic.RoadRoute)
local ClientState = require(script.Parent.Parent.ClientState)
local MapController = require(script.Parent.MapController)

local DeliveryController = {}

local MAX = 4 -- veículos desenhados ao mesmo tempo
local SPEED = 40
local PARK = 14 -- segundos parado na doca depois de entregar

type Trip = {
	key: string,
	vehicle: string,
	round: boolean,
	arrives: number, -- os.clock da chegada
	total: number,
	path: { RoadRoute.Point }?,
	model: Model?,
	acai: boolean?, -- leva mercadoria da açaiteria: baú com a marca
}
local trips: { [string]: Trip } = {}

local function part(model: Model, name: string, size: Vector3, at: CFrame, color: Color3)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.Parent = model
	return p
end

-- Modelo da biblioteca quando existe; senão, um baú simples. Frente em -Z,
-- rodas no Y 0 da peça base.
local function build(id: string, acai: boolean?): Model
	local spec = Vehicles.get(id) or Vehicles.TRUCK
	local model = Instance.new("Model")
	model.Name = "EmpireDelivery"
	local w, l, h = spec.size.w, spec.size.l, spec.size.h
	local base = part(model, "Base", Vector3.new(w, 1, l), CFrame.new(0, 1.6, 0), Color3.new())
	model.PrimaryPart = base
	base.PivotOffset = CFrame.new(0, -1.6, 0)
	if not AssetLibrary.place(`vehicles.{id}`, CFrame.new(), h, model) then
		local paint = Color3.fromRGB(spec.paint[1], spec.paint[2], spec.paint[3])
		part(
			model,
			"Cab",
			Vector3.new(w, h * 0.7, l * 0.28),
			CFrame.new(0, h * 0.35 + 1.6, -l * 0.36),
			paint
		)
		part(
			model,
			"Box",
			Vector3.new(w, h - 1.6, l * 0.7),
			CFrame.new(0, h / 2 + 0.8, l * 0.14),
			Color3.fromRGB(240, 240, 236)
		)
		for _, z in { -l * 0.33, l * 0.3 } do
			for _, x in { -w / 2, w / 2 } do
				local wheel = part(
					model,
					"Wheel",
					Vector3.new(1, 2.6, 2.6),
					CFrame.new(x, 1.3, z),
					Color3.fromRGB(28, 28, 32)
				)
				wheel.Shape = Enum.PartType.Cylinder
			end
		end
	else
		base.Transparency = 1
	end
	if acai then
		-- Placa da marca dos dois lados do baú, do tamanho do modelo que veio.
		local size = model:GetExtentsSize()
		local side = math.min(h * 0.45, 4.5)
		local plate = part(
			model,
			"Livery",
			Vector3.new(side, side, size.X + 0.1),
			CFrame.new(0, h * 0.58 + 0.5, l * 0.14) * CFrame.Angles(0, math.pi / 2, 0),
			Color3.new(1, 1, 1)
		)
		plate:SetAttribute("Brand", "bigacai")
		plate:SetAttribute("BrandBoth", true)
		plate:AddTag("EmpireBrand")
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	model.Parent = Workspace
	return model
end

local function destination(): RoadRoute.Point?
	local state = ClientState.get() :: any
	local dock = state and state.vehicle and state.vehicle.dock
	if dock then
		return { dock.x, dock.z }
	end
	local id = state and state.estate and state.estate.territoryId
	local territory = id and City.territoryById(id)
	if territory then
		local x, z = City.entrance(territory)
		return { x, z }
	end
	return nil
end

local function drop(trip: Trip)
	if trip.model then
		trip.model:Destroy()
	end
	MapController.setMark(trip.key, "")
	trips[trip.key] = nil
end

local function sync()
	local state = ClientState.get() :: any
	local pending = state and state.shop and state.shop.pending
	if not pending then
		return
	end
	local now = os.clock()
	local seen: { [string]: boolean } = {}
	for _, d in pending do
		-- Um veículo por chegada do pedido (viagens do motorista são separadas).
		local arrives = now + d.eta
		local key = if d.o then `{d.o}_{d.d or "s"}` else `{d.lot}`
		for _, trip in trips do
			if
				string.sub(trip.key, 1, #key + 1) == `{key}_`
				and math.abs(trip.arrives - arrives) < 8
			then
				key = trip.key
				break
			end
		end
		if not trips[key] then
			key = `{key}_{math.floor(arrives)}`
		end
		if seen[key] then
			continue
		end
		if not trips[key] then
			local count = 0
			for _ in trips do
				count += 1
			end
			if count >= MAX then
				continue
			end
			trips[key] = {
				key = key,
				vehicle = d.d or "truck",
				round = d.d ~= nil,
				arrives = arrives,
				total = math.max(d.s or d.eta, d.eta, 1),
			}
		end
		local product = Products.get(d.p)
		if product and product.segment == "acai" and not trips[key].acai then
			local trip = trips[key]
			trip.acai = true
			if trip.model then
				trip.model:Destroy()
				trip.model = nil
			end
		end
		trips[key].arrives = arrives
		seen[key] = true
	end
	-- Sumiu antes da hora (cancelado ou acelerado): encerra na doca.
	for key, trip in trips do
		if not seen[key] and trip.arrives > now then
			trip.arrives = now
		end
	end
end

local function step()
	local now = os.clock()
	local goal: RoadRoute.Point? = nil
	for _, trip in trips do
		local eta = trip.arrives - now
		if eta < -PARK then
			drop(trip)
			continue
		end
		local path = trip.path
		if not path then
			goal = goal or destination()
			if not goal then
				continue
			end
			path = MapController.path({ Vehicles.LOADING.x, Vehicles.LOADING.z }, goal :: any)
			trip.path = path
		end
		local x, z, dx, dz =
			RoadRoute.vehicleAt(path :: any, math.max(eta, 0), trip.total, trip.round, SPEED)
		MapController.setMark(trip.key, "🚚", x, z)
		-- Perto da câmera tem modelo; longe, só a marca no mapa.
		local camera = Workspace.CurrentCamera
		local near = camera and (camera.CFrame.Position - Vector3.new(x, 0, z)).Magnitude < 700
		if near then
			local model = trip.model or build(trip.vehicle, trip.acai)
			trip.model = model
			local at = Vector3.new(x, City.GROUND_Y + 0.3, z)
			model:PivotTo(CFrame.lookAt(at, at + Vector3.new(dx, 0, dz)))
		elseif trip.model then
			trip.model:Destroy()
			trip.model = nil
		end
	end
end

function DeliveryController.init() end

function DeliveryController.start()
	ClientState.subscribe(sync)
	RunService.Heartbeat:Connect(step)
end

return DeliveryController
