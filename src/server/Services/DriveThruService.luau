--!strict
--[[
	DriveThruService: drive-thru (Config/DriveThru, Logic/DriveThruLogic).

	O ShopService chama tick() no passo da loja. Abre com a empresa aberta, um
	atendente contratado, comida nas estações de receita e um caminho de mão
	única da rua até a rua. O pedido usa o cardápio, o preço e os ingredientes do
	balcão; a venda entra no negócio da estação (lanchonete, açaiteria...).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local DriveThru = require(ReplicatedStorage.Shared.Config.DriveThru)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local DriveThruLogic = require(ReplicatedStorage.Shared.Logic.DriveThruLogic)
local LayoutView = require(ReplicatedStorage.Shared.Logic.LayoutView)
local Parking = require(ReplicatedStorage.Shared.Logic.Parking)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local CustomerVisuals = require(script.Parent.Parent.World.CustomerVisuals)
local RoadPoints = require(script.Parent.Parent.World.RoadPoints)
local AccessService = require(script.Parent.AccessService)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local DriveThruService = {}

local CHOICES_EVERY = 3 -- segundos entre conferências do cardápio

-- Os carros daqui dividem a lista com os de clientes (1, 2...), a cena de teste
-- (-1) e o posto (-2 e -11 para baixo): começam bem longe.
local function carId(id: number): number
	return -1_000_000 - id
end

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

-- O trajeto só é refeito quando a planta muda (LayoutView.revision).
type Cache = {
	revision: number,
	has: boolean,
	plan: DriveThruLogic.Plan,
	choices: { any },
	age: number,
}
local caches: { [any]: Cache } = setmetatable({}, { __mode = "k" }) :: any

local function samePlan(a: DriveThruLogic.Plan, b: DriveThruLogic.Plan): boolean
	if a.missing ~= b.missing or #a.points ~= #b.points or #a.slots ~= #b.slots then
		return false
	end
	for i, p in a.points do
		if p.x ~= b.points[i].x or p.z ~= b.points[i].z then
			return false
		end
	end
	for i, s in a.slots do
		if s.at ~= b.slots[i].at or s.kind ~= b.slots[i].kind or s.pid ~= b.slots[i].pid then
			return false
		end
	end
	return true
end

local function planOf(profile: any): Cache
	local layout = profile.estate.layout
	local revision = LayoutView.revision(layout)
	local cache = caches[layout]
	if cache and cache.revision == revision then
		return cache
	end
	local has = DriveThruLogic.has(layout, DriveThru)
	local plan: DriveThruLogic.Plan = { missing = "menu", points = {}, slots = {} }
	if has then
		local size = Estate.gridCells()
		plan = DriveThruLogic.plan(
			layout,
			Catalog,
			BuildLogic,
			size,
			Parking.open(layout, Catalog, BuildLogic, size),
			DriveThru
		)
	end
	-- Obra longe da pista não mexe com a fila: o trajeto continua o mesmo.
	if cache and samePlan(cache.plan, plan) then
		cache.revision, cache.has = revision, has
		return cache
	end
	local new: Cache =
		{ revision = revision, has = has, plan = plan, choices = {}, age = math.huge }
	caches[layout] = new
	return new
end

local function choices(profile: any): { any }
	local off = AccessService.inoperative(profile)
	local out = {}
	for _, c in ShopLogic.recipeChoices(profile.shop, BuildService.workingLayout(profile), Store) do
		if not off[c.st.pid] then
			table.insert(out, c)
		end
	end
	return out
end

-- Por que não recebe carros (nil = recebe).
local function problem(profile: any, cache: Cache, workers: number): string?
	local shop = profile.shop
	return cache.plan.missing
		or (shop.drive and shop.drive.off and "off")
		or (not shop.open and "closed")
		or (workers <= 0 and "staff")
		or (#cache.choices == 0 and "food")
		or nil
end

-- Ponto do mundo na frente (positivo) ou atrás de uma peça.
local function beside(player: Player, layout: any, pid: string, gap: number): Vector3?
	local territory = EstateService.territoryOf(player)
	local entry = layout[pid]
	local item = entry and Catalog.get(entry.i)
	local cf = territory and item and BuildService.itemCFrame(territory, entry)
	if not cf or not item then
		return nil
	end
	local depth = item.d * Estate.CELL / 2
	return (cf * CFrame.new(0, 0, if gap > 0 then depth + gap else -depth + gap)).Position
end

local BAG = "drive_bag"

-- Em cima do balcão da janela de retirada.
local function counter(player: Player, layout: any, pid: string?): Vector3?
	local territory = EstateService.territoryOf(player)
	local entry = pid and layout[pid]
	local cf = territory and entry and BuildService.itemCFrame(territory, entry)
	return if cf then cf:PointToWorldSpace(Vector3.new(-0.6, 3.95, 0.9)) else nil
end

-- Lugar do atendente: atrás da janela de retirada.
function DriveThruService.post(player: Player, layout: any): Vector3?
	for _, pid in ShopLogic.sortedPids(layout) do
		if DriveThru.STAGES[layout[pid].i] == "pickup" then
			return beside(player, layout, pid, -1.5)
		end
	end
	return nil
end

local function charge(player: Player, profile: any, line: any): number?
	local res, sold = ShopLogic.assembleLine(profile.shop, line)
	if not res then
		return nil
	end
	local business = Products.businessOf(sold)
	if not profile.businesses[business] then
		profile.businesses[business] = ProfileSchema.defaultBusiness()
	end
	EconomyService.transact(player, {
		to = "personal",
		business = business,
		amount = res.price,
		reason = "drive.sale",
		category = "revenue",
	})
	local ups = ShopLogic.addXp(profile.shop, Store.XP_PER_UNIT, Store)
	if ups > 0 then
		notify(player, "notify.shop.levelUp", { level = profile.shop.level })
	end
	StateService.markDirty(player)
	return res.price
end

-- workers: atendente trabalhando (0 = ninguém ou salário atrasado).
function DriveThruService.tick(player: Player, profile: any, rt: any, dt: number, workers: number)
	local layout, shop = profile.estate.layout, profile.shop
	local cache = planOf(profile)
	if not rt.drive and not cache.has then
		return
	end
	cache.age += dt
	if cache.age >= CHOICES_EVERY then
		cache.age = 0
		cache.choices = choices(profile)
	end
	local trouble = problem(profile, cache, workers)
	if rt.driveTrouble ~= (trouble or "ok") then
		rt.driveTrouble = trouble or "ok"
		StateService.markDirty(player)
	end
	if not shop.drive then
		if trouble then
			return
		end
		shop.drive = DriveThruLogic.new()
	end
	-- Planta nova com carros no meio: eles somem e a fila recomeça no trajeto
	-- novo (sem cobrar de quem ainda não pagou).
	if rt.drivePlan ~= cache.plan then
		for _, car in if rt.drive then rt.drive.cars else {} do
			CustomerVisuals.releaseCar(rt.visuals, carId(car.id))
		end
		CustomerVisuals.bag(rt.visuals, BAG, nil)
		rt.drivePlan = cache.plan
		local seq = if rt.drive then rt.drive.seq else 0
		rt.drive = DriveThruLogic.newSim()
		rt.drive.seq = seq
	end
	local visuals = rt.visuals
	local territory = EstateService.territoryOf(player)
	local function leg(from: number, to: number): { Vector3 }
		local cells = {}
		for i = from, to do
			table.insert(cells, cache.plan.points[i])
		end
		return if territory then RoadPoints.of(territory, cells) else {}
	end
	local slots = cache.plan.slots
	local events = DriveThruLogic.step(rt.drive, shop.drive, {
		plan = cache.plan,
		ready = trouble == nil,
		rate = 1,
		demand = DriveThru.PULL
			* math.min(1, #cache.choices / DriveThru.MENU_FULL)
			* (rt.sim.boost or 1),
		cell = Estate.CELL,
		choose = function()
			return ShopLogic.recipeOrder(shop, choices(profile), rt.rng, Store)
		end,
		charge = function(line)
			return charge(player, profile, line)
		end,
	}, dt, DriveThru)
	for _, e in events do
		local id = carId(e.id)
		if e.kind == "arrive" and territory then
			local route = leg(e.from :: number, e.to :: number)
			table.insert(route, 1, RoadPoints.street(territory))
			if CustomerVisuals.arrival(visuals, id, `drive_{e.id}`, route) > 0 then
				CustomerVisuals.driveAlong(visuals, id, route)
			end
		elseif e.kind == "move" then
			CustomerVisuals.driveAlong(visuals, id, leg(e.from :: number, e.to :: number))
			-- Próximo da janela: o pedido dele já aparece no balcão.
			if e.to == slots[#slots].at then
				for _, car in rt.drive.cars do
					if car.id == e.id and car.order then
						CustomerVisuals.bag(
							visuals,
							BAG,
							counter(player, layout, slots[#slots].pid)
						)
					end
				end
			end
		elseif e.kind == "exit" and territory then
			local route = leg(e.from :: number, #cache.plan.points)
			table.insert(route, RoadPoints.street(territory))
			CustomerVisuals.driveAlong(visuals, id, route, true)
		elseif e.kind == "sale" then
			local car = CustomerVisuals.carAt(visuals, id)
			notify(player, "fx.sale", { amount = e.amount, point = car and car.Position })
		elseif e.kind == "hand" then
			local car = CustomerVisuals.carAt(visuals, id)
			local from = counter(player, layout, slots[#slots].pid)
			CustomerVisuals.gesture(visuals, `staff_{DriveThru.ROLE}_1`, "scan")
			if car and from then
				-- Janela do motorista, do lado de quem entrega.
				local side = if car:PointToObjectSpace(from).X < 0 then -3.3 else 3.3
				CustomerVisuals.handBag(
					visuals,
					BAG,
					from,
					car:PointToWorldSpace(Vector3.new(side, 3.4, -0.5))
				)
			end
		elseif e.kind == "missing" then
			-- Acabou o que dava para fazer: confere o cardápio já.
			cache.age = math.huge
		end
	end
end

function DriveThruService.toggle(player: Player)
	local profile = DataService.getProfile(player)
	if not profile or not planOf(profile).has then
		return
	end
	profile.shop.drive = profile.shop.drive or DriveThruLogic.new()
	local saved = profile.shop.drive
	saved.off = if saved.off then nil else true
	notify(player, if saved.off then "notify.drive.closed" else "notify.drive.opened")
	StateService.markDirty(player)
end

function DriveThruService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile or not planOf(profile).has then
			return
		end
		local cache = planOf(profile)
		if cache.age == math.huge then
			cache.choices, cache.age = choices(profile), 0
		end
		local saved = profile.shop.drive
		local queue = 0
		for _, slot in cache.plan.slots do
			if slot.kind == "queue" then
				queue += 1
			end
		end
		state.drive = {
			missing = problem(profile, cache, profile.shop.staff[DriveThru.ROLE] or 0),
			off = saved ~= nil and saved.off == true,
			queue = queue,
			menu = #cache.choices,
			full = DriveThru.MENU_FULL,
			n = if saved then saved.n else 0,
			r = if saved then saved.r else 0,
		}
	end)
end

function DriveThruService.start()
	SecurityService.listen("DriveThruOpen", {
		capacity = 4,
		perSecond = 1,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, DriveThruService.toggle)
end

return DriveThruService
