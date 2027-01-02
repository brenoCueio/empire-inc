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
local LayoutView = require(ReplicatedStorage.Shared.Logic.LayoutView)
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

-- Só as peças do posto, refeitas quando a planta muda.
local pieces: { [any]: { revision: number, list: { [string]: any } } } = setmetatable(
	{},
	{ __mode = "k" }
) :: any
local function station(layout: { [string]: any }): { [string]: any }
	local revision = LayoutView.revision(layout)
	local cache = pieces[layout]
	if not cache or cache.revision ~= revision then
		cache = { revision = revision, list = {} }
		for pid, e in layout do
			if
				Infra.BAYS[e.i]
				or Fuel.EQUIPMENT[e.i]
				or Fuel.TANKS[e.i]
				or Fuel.CANOPIES[e.i]
				or Fuel.SIGNS[e.i]
				or Fuel.STORE_SIGNS[e.i]
			then
				cache.list[pid] = e
			end
		end
		pieces[layout] = cache
	end
	return cache.list
end

local function survey(profile: any): FuelLogic.Survey
	return FuelLogic.survey(
		station(profile.estate.layout),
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
	rt.fuelStand = nil
	CustomerVisuals.hose(rt.visuals, `hose_{id}`, nil, nil)
	CustomerVisuals.remove(rt.visuals, `fuel_{id}`)
end

-- Lugar do gerente: ao lado do primeiro tanque.
function FuelService.managerPost(player: Player, layout: any): Vector3?
	local territory = EstateService.territoryOf(player)
	local first = nil
	for pid, e in station(layout) do
		if Fuel.TANKS[e.i] and (not first or pid < first) then
			first = pid
		end
	end
	local entry = first and layout[first]
	local cf = territory and entry and BuildService.itemCFrame(territory, entry)
	local item = entry and Catalog.get(entry.i)
	return if cf and item then cf:PointToWorldSpace(Vector3.new(item.w * 2 + 1.5, 0, 0)) else nil
end

-- Lugar do frentista: no carro que está abastecendo, ou ao lado da bomba.
function FuelService.post(player: Player, layout: any, rt: any): Vector3?
	if rt.fuelStand then
		return rt.fuelStand
	end
	local territory = EstateService.territoryOf(player)
	local first = nil
	for pid, e in station(layout) do
		if Fuel.PUMPS[e.i] and (not first or pid < first) then
			first = pid
		end
	end
	local cf = territory and first and BuildService.itemCFrame(territory, layout[first])
	return if cf then cf:PointToWorldSpace(Vector3.new(2.8, 0, 0)) else nil
end

-- O motorista desce (ou o frentista vem), pega a mangueira e fica ao lado do
-- carro. Na lavagem ninguém desce.
local function startHose(
	player: Player,
	rt: any,
	profile: any,
	e: FuelLogic.Event,
	pump: string,
	attended: boolean
)
	local service = Fuel.SERVICES[e.service :: string]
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
		model:SetAttribute("FuelKind", e.service)
		-- Por último: é a mudança que o cliente escuta.
		model:SetAttribute("FuelAt", serverNow())
	end
	if not cf or not car or (service and not service.hose) then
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
	local stand = cf.Position + way.Unit * 2.4 + Vector3.new(-way.Unit.Z, 0, way.Unit.X) * 1.4
	local worker = `staff_{Fuel.ROLE}_1`
	if attended and not service and CustomerVisuals.has(rt.visuals, worker) then
		rt.fuelStand = stand
		CustomerVisuals.walkTo(rt.visuals, worker, { stand }, function()
			CustomerVisuals.pose(rt.visuals, worker, nil, filler)
			CustomerVisuals.gesture(rt.visuals, worker, "pick")
		end)
		return
	end
	local key = `fuel_{e.id}`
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

local function place(
	player: Player,
	profile: any,
	liters: number,
	kind: string,
	key: string
): boolean
	local shop = profile.shop
	local cost = FuelLogic.cost(liters, Fuel, kind)
	business(profile)
	local ok = EconomyService.transact(player, {
		from = "personal",
		business = Fuel.BUSINESS,
		amount = cost,
		reason = "fuel.order",
		category = "expense",
	})
	if not ok then
		return false
	end
	shop.fuel = shop.fuel or FuelLogic.new()
	FuelLogic.order(shop.fuel, liters, os.time(), Fuel, kind)
	notify(player, key, { l = liters, amount = cost, name = `@fuel.type.{kind}` })
	StateService.markDirty(player)
	return true
end

-- Uma unidade de óleo para quem abasteceu. take tira do expositor e devolve
-- preço e custo (nil = sem óleo exposto).
local function oil(
	player: Player,
	profile: any,
	saved: any,
	point: Vector3?,
	take: () -> (number?, number?)
)
	local price, cost = take()
	if not price then
		return
	end
	saved.s = saved.s or {}
	local count = saved.s.oil or { n = 0, r = 0 }
	saved.s.oil = count
	count.n += 1
	count.r += price
	EconomyService.transact(player, {
		id = `fuel_oil_{player.UserId}_{count.n}`,
		to = "personal",
		business = Fuel.BUSINESS,
		amount = price,
		reason = "fuel.oil",
		category = "revenue",
	})
	local b = profile.businesses[Fuel.BUSINESS] :: any
	b.cogs = (b.cogs or 0) + (cost or 0)
	notify(player, "fx.sale", { amount = price, point = point })
end

-- rt: o que o ShopService guarda por loja (desenho, sorteio, divulgação).
-- attended: frentista trabalhando.
function FuelService.tick(
	player: Player,
	profile: any,
	rt: any,
	dt: number,
	carTrip: CarTrip,
	attended: boolean?,
	invite: ((number) -> boolean)?, -- leva o carro para a loja (conveniência)
	takeOil: (() -> (number?, number?))?, -- tira um óleo do expositor
	managed: boolean? -- gerente do posto trabalhando
)
	local saved: FuelLogic.Saved? = profile.shop.fuel
	if not saved and next(station(profile.estate.layout)) == nil then
		return
	end
	local s = survey(profile)
	if not saved then
		-- Serviços não dependem da primeira compra de combustível.
		if next(s.bays) == nil then
			return
		end
		saved = FuelLogic.new()
		profile.shop.fuel = saved
	end
	assert(saved, "posto sem dados")
	truck(player, profile, rt, s, carTrip)
	rt.fuelEmpty = rt.fuelEmpty or {}
	for kind, liters in FuelLogic.deliver(saved, os.time()) do
		rt.fuelEmpty[kind] = nil
		notify(player, "notify.fuel.delivered", { l = liters, name = `@fuel.type.{kind}` })
		StateService.markDirty(player)
	end
	if managed and s.count.fuel then
		local liters, kind = FuelLogic.restock(saved, s.tanks, profile.personal.cash, Fuel)
		if liters and kind then
			place(player, profile, liters, kind, "notify.fuel.manager")
		end
	end
	rt.fuel = rt.fuel or FuelLogic.newSim()
	local sim: FuelLogic.Sim = rt.fuel
	local visuals = rt.visuals
	local paid: { [number]: boolean } = {} -- atendidos neste passo
	for _, e in FuelLogic.step(sim, saved, s, dt, rt.rng, Fuel, rt.sim.boost, attended) do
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
			startHose(player, rt, profile, e, s.bays[e.bay], attended == true)
		elseif e.kind == "pay" then
			CustomerVisuals.gesture(visuals, `fuel_{e.id}`, "pick")
		elseif e.kind == "sale" then
			local kind = e.service :: string
			local fuel = Fuel.TYPES[kind] ~= nil
			paid[e.id] = Fuel.VISITORS[kind] == true
			-- A gasolina mantém o número antigo das vendas.
			local count = if fuel then FuelLogic.tank(saved, kind).n else (saved.s :: any)[kind].n
			business(profile)
			EconomyService.transact(player, {
				id = if kind == "fuel"
					then `fuel_{player.UserId}_{count}`
					else `fuel_{kind}_{player.UserId}_{count}`,
				to = "personal",
				business = Fuel.BUSINESS,
				amount = e.amount :: number,
				reason = if kind == "fuel" then "fuel.sale" else `fuel.{kind}`,
				category = "revenue",
			})
			local b = profile.businesses[Fuel.BUSINESS] :: any
			if fuel and b and e.l then
				b.cogs = (b.cogs or 0) + FuelLogic.cost(e.l :: number, Fuel, kind)
			end
			local car = CustomerVisuals.carAt(visuals, id)
			notify(player, "fx.sale", { amount = e.amount, point = car and car.Position })
			if fuel and attended and takeOil and rt.rng() < Fuel.OIL_CHANCE then
				oil(player, profile, saved, car and car.Position, takeOil)
			end
			StateService.markDirty(player)
		elseif e.kind == "leave" then
			stopHose(rt, e.id)
			if
				s.store
				and paid[e.id]
				and invite
				and rt.rng() < Fuel.VISIT_CHANCE
				and invite(id)
			then
				saved.v = (saved.v or 0) + 1
			else
				CustomerVisuals.driveOut(visuals, id)
			end
		elseif e.kind == "gone" then
			stopHose(rt, e.id)
			CustomerVisuals.releaseCar(visuals, id)
		end
	end
	-- Acabou: avisa uma vez, até a próxima entrega.
	for kind in s.tanks do
		local tank = FuelLogic.tank(saved, kind)
		if
			s.count.fuel
			and not s.missing
			and tank.n > 0
			and tank.l < Fuel.TYPES[kind].min
			and FuelLogic.onTheWay(saved, kind) == 0
			and not rt.fuelEmpty[kind]
		then
			rt.fuelEmpty[kind] = true
			notify(player, "notify.fuel.empty", { name = `@fuel.type.{kind}` })
		end
	end
end

function FuelService.buy(player: Player, liters: number, kind: string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local s = survey(profile)
	local shop = profile.shop
	local fuel = kind or "fuel"
	local err = FuelLogic.refuse(shop.fuel, liters, s.tanks[fuel] or 0, Fuel, fuel)
	if err then
		notify(player, `notify.fuel.{err}`)
		return
	end
	if not place(player, profile, liters, fuel, "notify.fuel.ordered") then
		notify(player, "notify.noFunds")
	end
end

-- Modo de teste: tanques cheios. Com gerente, a gasolina começa perto do ponto
-- em que ele compra, para dar para ver a compra em poucos minutos.
function FuelService.devFill(profile: any)
	profile.shop.fuel = profile.shop.fuel or FuelLogic.new()
	for kind, liters in survey(profile).tanks do
		local tank = FuelLogic.tank(profile.shop.fuel, kind, true)
		if kind == "fuel" and (profile.shop.staff[Fuel.MANAGER] or 0) > 0 then
			tank.l = math.max(tank.l, math.floor(liters * (Fuel.LOW + 0.05)))
		else
			tank.l = liters
		end
	end
end

function FuelService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local s = survey(profile)
		if s.total == 0 and s.capacity == 0 and not profile.shop.fuel then
			state.fuel = { missing = s.missing, count = {}, types = {} }
			return
		end
		local saved: FuelLogic.Saved = profile.shop.fuel or FuelLogic.new()
		local working, way = 0, {}
		for _ in s.bays do
			working += 1
		end
		for _, o in saved.due do
			table.insert(way, { l = o.l, k = o.k or "fuel", eta = math.max(0, o.at - os.time()) })
		end
		-- Por tipo com tanque; n, r e c somam todos.
		local types, n, r, c = {}, 0, 0, 0
		for _, kind in Fuel.TYPE_ORDER do
			local tank = FuelLogic.tank(saved, kind)
			n, r, c = n + tank.n, r + tank.r, c + tank.c
			if s.tanks[kind] then
				types[kind] = { l = tank.l, cap = s.tanks[kind] }
			end
		end
		state.fuel = {
			types = types,
			bays = s.total,
			working = working,
			missing = s.missing,
			n = n,
			r = r,
			c = c,
			way = way,
			count = s.count,
			sold = saved.s,
			store = s.store,
			visits = saved.v or 0,
			lure = math.floor((s.lure - 1) * 100 + 0.5),
		}
	end)
end

function FuelService.start()
	SecurityService.listen("BuyFuel", {
		capacity = 4,
		perSecond = 1,
		validate = function(liters: any, kind: any, ...)
			return select("#", ...) == 0
				and type(liters) == "number"
				and table.find(Fuel.ORDERS, liters) ~= nil
				and (kind == nil or (type(kind) == "string" and Fuel.TYPES[kind] ~= nil))
		end,
	}, FuelService.buy)
end

return FuelService
