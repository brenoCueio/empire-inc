--!strict
--[[
	FuelService: posto de combustível (Config/Fuel, Logic/FuelLogic).

	O ShopService chama tick() no passo da loja; o posto vende com a empresa
	aberta ou fechada. O carro usa a mesma malha de ruas das vagas (carTrip) e
	para na baia. A venda entra no livro-caixa no fim do pagamento, no negócio
	"fuel", e a compra do fornecedor sai dele.
	Atributos na bomba (o FuelController desenha): FuelLiters, FuelDur, FuelAt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Fuel = require(ReplicatedStorage.Shared.Config.Fuel)
local Infra = require(ReplicatedStorage.Shared.Config.Infra)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local FuelLogic = require(ReplicatedStorage.Shared.Logic.FuelLogic)
local Parking = require(ReplicatedStorage.Shared.Logic.Parking)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local CustomerVisuals = require(script.Parent.Parent.World.CustomerVisuals)
local AccessService = require(script.Parent.AccessService)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local FuelService = {}

-- Carros do posto e o caminhão dividem a lista de carros dos clientes: números
-- negativos, longe do carro da cena de teste (-1).
local TRUCK = -2
local function carId(id: number): number
	return -10 - id
end

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function survey(profile: any): FuelLogic.Survey
	return FuelLogic.survey(
		profile.estate.layout,
		Catalog,
		BuildLogic,
		Infra.BAYS,
		Parking.areas,
		Fuel,
		AccessService.inoperative(profile)
	)
end

local function business(profile: any)
	if not profile.businesses[Fuel.BUSINESS] then
		profile.businesses[Fuel.BUSINESS] = ProfileSchema.defaultBusiness()
	end
end

local function pumpModel(player: Player, pid: string): Model?
	local _, estate = EstateService.territoryOf(player)
	local items = estate and estate:FindFirstChild("Items")
	local m = items and items:FindFirstChild(pid)
	return if m and m:IsA("Model") then m else nil
end

local function serverNow(): number
	local ok, now = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok then now else os.clock()
end

local function driveSeconds(points: { Vector3 }): number
	local sum = 0
	for i = 2, #points do
		sum += (points[i] - points[i - 1]).Magnitude / 16 + 0.06
	end
	return sum
end

local function stopHose(rt: any, id: number)
	CustomerVisuals.hose(rt.visuals, `hose_{id}`, nil, nil)
	CustomerVisuals.remove(rt.visuals, `fuel_{id}`)
end

-- O motorista desce, pega a mangueira e fica ao lado do carro.
local function startHose(player: Player, rt: any, profile: any, e: FuelLogic.Event, pump: string)
	local territory = EstateService.territoryOf(player)
	local entry = profile.estate.layout[pump]
	local cf = territory and entry and BuildService.itemCFrame(territory, entry)
	local car = CustomerVisuals.carAt(rt.visuals, carId(e.id))
	local model = pumpModel(player, pump)
	if model then
		if not model:HasTag(Fuel.TAG) then
			model:AddTag(Fuel.TAG)
		end
		model:SetAttribute("FuelLiters", e.l)
		model:SetAttribute("FuelDur", e.seconds)
		-- Por último: é a mudança que o cliente escuta.
		model:SetAttribute("FuelAt", serverNow())
	end
	if not cf or not car then
		return
	end
	local way = car.Position - cf.Position
	way = Vector3.new(way.X, 0, way.Z)
	-- Bocal na lateral do carro, perto do canto mais próximo da bomba.
	local gap = car:PointToObjectSpace(cf.Position)
	local filler = car:PointToWorldSpace(
		Vector3.new(if gap.X < 0 then -2.6 else 2.6, 2.2, if gap.Z < 0 then -3.5 else 3.5)
	)
	CustomerVisuals.hose(
		rt.visuals,
		`hose_{e.id}`,
		cf:PointToWorldSpace(Vector3.new(0.95, 2.4, 0.2)),
		filler
	)
	local key = `fuel_{e.id}`
	local stand = cf.Position + way.Unit * 2.4 + Vector3.new(-way.Unit.Z, 0, way.Unit.X) * 1.4
	CustomerVisuals.spawnWorker(rt.visuals, key, "visitor", "", stand)
	CustomerVisuals.pose(rt.visuals, key, nil, filler)
	CustomerVisuals.gesture(rt.visuals, key, "pick")
end

type CarTrip = (any, any, { [string]: boolean }, string?) -> any

-- O caminhão sai da avenida um pouco antes da hora e descarrega na rua interna.
local function truck(player: Player, profile: any, rt: any, s: FuelLogic.Survey, carTrip: CarTrip)
	local saved: FuelLogic.Saved = profile.shop.fuel
	local first = nil
	for _, o in saved.due do
		first = math.min(first or math.huge, o.at)
	end
	if not first or rt.fuelTruck == first or first - os.time() > Fuel.TRUCK_LEAD then
		return
	end
	rt.fuelTruck = first
	local territory = EstateService.territoryOf(player)
	local bay = next(s.bays)
	local trip = territory and bay and carTrip(territory, profile.estate.layout, {}, bay)
	if not trip or rt.visuals.cars[TRUCK] then
		return
	end
	-- Não entra na baia: para antes da faixa de manobra.
	local route = {}
	for i = 1, math.max(2, #trip.route - 5) do
		route[i] = trip.route[i]
	end
	local seconds = CustomerVisuals.arrival(rt.visuals, TRUCK, "fuel_truck", route, nil, Fuel.TRUCK)
	if seconds > 0 then
		CustomerVisuals.driveIn(rt.visuals, TRUCK)
		task.delay(seconds + 1 + Fuel.UNLOAD_SECONDS, function()
			CustomerVisuals.driveOut(rt.visuals, TRUCK)
		end)
	end
end

-- rt: o que o ShopService guarda por loja (desenho, sorteio, divulgação).
function FuelService.tick(player: Player, profile: any, rt: any, dt: number, carTrip: CarTrip)
	local saved: FuelLogic.Saved? = profile.shop.fuel
	if not saved then
		return
	end
	local s = survey(profile)
	truck(player, profile, rt, s, carTrip)
	local landed = FuelLogic.deliver(saved, os.time())
	if landed > 0 then
		rt.fuelEmpty = nil
		notify(player, "notify.fuel.delivered", { l = landed })
		StateService.markDirty(player)
	end
	rt.fuel = rt.fuel or FuelLogic.newSim()
	local sim: FuelLogic.Sim = rt.fuel
	local visuals = rt.visuals
	for _, e in FuelLogic.step(sim, saved, s, dt, rt.rng, Fuel, rt.sim.boost) do
		local id = carId(e.id)
		if e.kind == "arrive" then
			local territory = EstateService.territoryOf(player)
			local trip = territory
				and carTrip(territory, profile.estate.layout, visuals.busy, e.bay)
			if trip then
				local seconds = CustomerVisuals.arrival(visuals, id, trip.pid, trip.route, trip.out)
				if seconds > 0 then
					-- A volta pode ser mais longa (rampa ou rua de mão única).
					local back = if trip.out then driveSeconds(trip.out.points) else 0
					FuelLogic.setDrive(sim, e.id, math.max(seconds, back) + 0.5)
					CustomerVisuals.driveIn(visuals, id)
				end
			end
		elseif e.kind == "fill" then
			startHose(player, rt, profile, e, s.bays[e.bay])
		elseif e.kind == "pay" then
			CustomerVisuals.gesture(visuals, `fuel_{e.id}`, "pick")
		elseif e.kind == "sale" then
			business(profile)
			EconomyService.transact(player, {
				id = `fuel_{player.UserId}_{saved.n}`,
				to = "personal",
				business = Fuel.BUSINESS,
				amount = e.amount :: number,
				reason = "fuel.sale",
				category = "revenue",
			})
			local b = profile.businesses[Fuel.BUSINESS] :: any
			if b and e.l then
				b.cogs = (b.cogs or 0) + FuelLogic.cost(e.l :: number, Fuel)
			end
			local car = CustomerVisuals.carAt(visuals, id)
			notify(player, "fx.sale", { amount = e.amount, point = car and car.Position })
			StateService.markDirty(player)
		elseif e.kind == "leave" then
			stopHose(rt, e.id)
			CustomerVisuals.driveOut(visuals, id)
		elseif e.kind == "gone" then
			stopHose(rt, e.id)
			CustomerVisuals.releaseCar(visuals, id)
		end
	end
	-- Acabou: avisa uma vez, até a próxima entrega.
	if
		not s.missing
		and saved.n > 0
		and saved.l < Fuel.MIN_LITERS
		and #saved.due == 0
		and not rt.fuelEmpty
	then
		rt.fuelEmpty = true
		notify(player, "notify.fuel.empty")
	end
end

function FuelService.buy(player: Player, liters: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local s = survey(profile)
	local shop = profile.shop
	local err = FuelLogic.refuse(shop.fuel, liters, s.capacity, Fuel)
	if err then
		notify(player, `notify.fuel.{err}`)
		return
	end
	local cost = FuelLogic.cost(liters, Fuel)
	business(profile)
	local ok = EconomyService.transact(player, {
		from = "personal",
		business = Fuel.BUSINESS,
		amount = cost,
		reason = "fuel.order",
		category = "expense",
	})
	if not ok then
		notify(player, "notify.noFunds")
		return
	end
	shop.fuel = shop.fuel or FuelLogic.new()
	FuelLogic.order(shop.fuel, liters, os.time(), Fuel)
	notify(player, "notify.fuel.ordered", { l = liters, amount = cost })
	StateService.markDirty(player)
end

-- Modo de teste: tanques cheios.
function FuelService.devFill(profile: any)
	profile.shop.fuel = profile.shop.fuel or FuelLogic.new()
	profile.shop.fuel.l = survey(profile).capacity
end

function FuelService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local s = survey(profile)
		if s.total == 0 and s.capacity == 0 and not profile.shop.fuel then
			state.fuel = { missing = s.missing }
			return
		end
		local saved: FuelLogic.Saved = profile.shop.fuel or FuelLogic.new()
		local working, way = 0, {}
		for _ in s.bays do
			working += 1
		end
		for _, o in saved.due do
			table.insert(way, { l = o.l, eta = math.max(0, o.at - os.time()) })
		end
		state.fuel = {
			l = saved.l,
			capacity = s.capacity,
			bays = s.total,
			working = working,
			missing = s.missing,
			n = saved.n,
			r = saved.r,
			c = saved.c,
			way = way,
		}
	end)
end

function FuelService.start()
	SecurityService.listen("BuyFuel", {
		capacity = 4,
		perSecond = 1,
		validate = function(liters: any, ...)
			return select("#", ...) == 0
				and type(liters) == "number"
				and table.find(Fuel.ORDERS, liters) ~= nil
		end,
	}, FuelService.buy)
end

return FuelService
