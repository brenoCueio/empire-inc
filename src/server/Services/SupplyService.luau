--!strict
--[[
	SupplyService: pedidos do carrinho do fornecedor (compra por unidade) e o
	caderno de compras (favoritos, listas, filtros salvos, vendas recentes).

	O cliente manda só o modo e as linhas { produto, unidades }. Nível, espaço,
	preço, salário do motorista e saldo são calculados aqui. O pedido é tudo ou
	nada: se um negócio do pedido não puder ser cobrado, os já cobrados voltam.
	Regras puras em OrderLogic e SupplyBook.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local Products = require(Shared.Config.Products)
local Vehicles = require(Shared.Config.Vehicles)
local DriverLogic = require(Shared.Logic.DriverLogic)
local FleetLogic = require(Shared.Logic.FleetLogic)
local FolderLogic = require(Shared.Logic.FolderLogic)
local OrderLogic = require(Shared.Logic.OrderLogic)
local RewardLogic = require(Shared.Logic.RewardLogic)
local ShopLogic = require(Shared.Logic.ShopLogic)
local StockLogic = require(Shared.Logic.StockLogic)
local SupplyBook = require(Shared.Logic.SupplyBook)
local Validate = require(Shared.Logic.Validate)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local BrandService = require(script.Parent.BrandService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)
local VehicleService = require(script.Parent.VehicleService)

local SupplyService = {}

local ACCOUNT = "personal"
local busy: { [Player]: boolean } = {}

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

-- Manda o caderno ao dono (fora do estado geral: pode ter centenas de ids).
local function sync(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local book = profile.supply or SupplyBook.new()
	NetService.get("SupplySync"):FireClient(player, {
		no = book.no,
		fav = book.fav,
		got = book.got,
		sold = SupplyBook.recentSales(book, os.time()),
		lists = book.lists,
		last = book.last or {},
		view = book.view,
		cart = book.cart or {},
		-- Modo de teste usa outro perfil: o aparelho troca de carrinho junto.
		test = DataService.inSandbox(player),
	})
end

local function pay(
	player: Player,
	profile: any,
	parts: { [string]: number },
	number: number
): boolean
	local ids = {}
	for id, amount in parts do
		if amount > 0 then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	local done = {}
	for _, id in ids do
		if not profile.businesses[id] then
			profile.businesses[id] = ProfileSchema.defaultBusiness()
		end
		local ok = EconomyService.transact(player, {
			id = `supply_{player.UserId}_{number}_{id}`,
			from = ACCOUNT,
			business = id,
			amount = parts[id],
			reason = "supply.order",
			category = "expense",
		})
		if not ok then
			for _, back in done do
				EconomyService.transact(player, {
					id = `supply_{player.UserId}_{number}_{back}_back`,
					to = ACCOUNT,
					business = back,
					amount = parts[back],
					reason = "supply.order",
					category = "expense",
				})
			end
			return false
		end
		table.insert(done, id)
	end
	return true
end

local function place(player: Player, mode: string, raw: any)
	local profile = DataService.getProfile(player)
	local lines = OrderLogic.parse(raw)
	if not profile or not lines or not EstateService.territoryId(player) then
		return
	end
	local shop = profile.shop
	local layout = profile.estate.layout
	local function refuse(err: string, params: { [string]: any }?)
		notify(player, `notify.supply.{err}`, params)
		NetService.get("OrderPlaced"):FireClient(player, false, err)
	end
	local err, which =
		OrderLogic.validate(shop, layout, lines, mode, ShopLogic.levelOf(profile), Products)
	if err then
		refuse(
			if err == "invalid" then "invalid_boxes" else err,
			if which then { name = `@product.{which}` } else nil
		)
		return
	end
	local fleet = shop.fleet or FleetLogic.new()
	local vehicle: any = Vehicles.get(fleet.active) or Vehicles.PICKUP
	if mode == "driver" then
		vehicle = DriverLogic.freeVehicle(shop, fleet, Vehicles)
		if not vehicle then
			refuse("no_vehicle")
			return
		end
	end
	local trip = DriverLogic.tripSeconds(vehicle, Vehicles.DRIVER)
	local seconds = StockLogic.deliverySeconds(layout, Products)
	local opts: any = {
		vehicle = vehicle,
		driver = Vehicles.DRIVER,
		tripSeconds = trip,
		deliverySeconds = seconds,
	}
	local quote = OrderLogic.quote(lines, mode, Products, opts)
	-- Entrega grátis (recompensa): vale para um pedido do tamanho de sempre.
	local free = mode == "delivery"
		and profile.rewards ~= nil
		and OrderLogic.freeApplies(quote, profile.rewards.free, Products)
	if free then
		opts.freeDelivery = true
		quote = OrderLogic.quote(lines, mode, Products, opts)
	end
	if profile.personal.cash < quote.total then
		refuse("no_funds", { amount = quote.total })
		return
	end
	local book = SupplyBook.of(profile)
	local number = book.no + 1
	if not pay(player, profile, OrderLogic.byBusiness(quote, Products, "minimarket"), number) then
		refuse("no_funds", { amount = quote.total })
		return
	end
	local now = os.time()
	SupplyBook.noteOrder(book, lines, now)
	book.cart = nil
	if mode == "delivery" then
		OrderLogic.placeDelivery(shop, quote, number, now, seconds)
	elseif mode == "driver" then
		OrderLogic.placeDriver(
			shop,
			quote,
			number,
			now,
			vehicle.id,
			vehicle.capacity,
			trip,
			Products
		)
	else
		OrderLogic.placePickup(shop, quote, number, Products)
	end
	if free then
		RewardLogic.takeFreeDelivery(profile.rewards)
		notify(player, "notify.reward.freeDelivery", { n = profile.rewards.free })
	end
	notify(player, `notify.order.{mode}`, {
		n = OrderLogic.code(number),
		units = quote.units,
		boxes = quote.boxes,
		trips = quote.trips,
		amount = quote.total,
		min = if quote.seconds % 60 == 0
			then `{quote.seconds // 60} min`
			else `{quote.seconds // 60} min {quote.seconds % 60} s`,
	})
	NetService.get("OrderPlaced"):FireClient(player, true, mode, number)
	StateService.markDirty(player)
	sync(player)
	-- Já está no pátio com o veículo: a carga sobe na hora.
	if mode == "pickup" then
		VehicleService.collectIfThere(player)
	end
end

local function saveList(player: Player, rawName: string, raw: any)
	local profile = DataService.getProfile(player)
	local lines = OrderLogic.parse(raw)
	if not profile or not lines or busy[player] then
		return
	end
	for _, line in lines do
		if not OrderLogic.buyable(Products.get(line.p)) then
			return
		end
	end
	local name, err = FolderLogic.clean(rawName)
	if not name then
		notify(player, `notify.folder.{err}`, { max = SupplyBook.NAME_MAX })
		return
	end
	-- Nome digitado passa pelo filtro do Roblox, como nas pastas do Construir.
	busy[player] = true
	local filtered = BrandService._filter(name, player.UserId)
	busy[player] = nil
	if DataService.getProfile(player) ~= profile then
		return
	end
	if filtered ~= name then
		notify(player, `notify.folder.{if filtered == nil then "filterFail" else "filtered"}`)
		return
	end
	if SupplyBook.saveList(SupplyBook.of(profile), name, lines) then
		notify(player, "notify.supply.listSaved", { name = name })
	else
		notify(player, "notify.supply.listFull", { max = SupplyBook.MAX_LISTS })
	end
	StateService.markDirty(player)
	sync(player)
end

function SupplyService.init() end

function SupplyService.start()
	SecurityService.listen("PlaceOrder", {
		capacity = 4,
		perSecond = 1,
		validate = function(mode: any, lines: any, ...)
			return select("#", ...) == 0
				and type(mode) == "string"
				and table.find(OrderLogic.MODES :: any, mode) ~= nil
				and OrderLogic.parse(lines) ~= nil
		end,
	}, place)
	SecurityService.listen("RequestSupply", {
		capacity = 4,
		perSecond = 1,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, sync)
	SecurityService.listen("SupplyFavorite", {
		capacity = 10,
		perSecond = 5,
		validate = function(id: any, on: any, ...)
			return select("#", ...) == 0 and Validate.identifier(id, 64) and Validate.boolean(on)
		end,
	}, function(player: Player, id: string, on: boolean)
		local profile = DataService.getProfile(player)
		if not profile or not OrderLogic.buyable(Products.get(id)) then
			return
		end
		if not SupplyBook.setFavorite(SupplyBook.of(profile), id, on) then
			notify(player, "notify.supply.favFull", { max = SupplyBook.MAX_FAVS })
		end
		sync(player)
	end)
	SecurityService.listen("SaveSupplyList", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(name: any, lines: any, ...)
			return select("#", ...) == 0
				and Validate.string(name, 120)
				and OrderLogic.parse(lines) ~= nil
		end,
	}, saveList)
	SecurityService.listen("RemoveSupplyList", {
		capacity = 4,
		perSecond = 1,
		validate = function(name: any, ...)
			return select("#", ...) == 0 and Validate.string(name, 120)
		end,
	}, function(player: Player, name: string)
		local profile = DataService.getProfile(player)
		if profile and profile.supply and SupplyBook.deleteList(profile.supply, name) then
			sync(player)
		end
	end)
	SecurityService.listen("SaveSupplyView", {
		capacity = 4,
		perSecond = 1,
		validate = function(view: any, ...)
			return select("#", ...) == 0 and SupplyBook.cleanView(view) ~= nil
		end,
	}, function(player: Player, view: any)
		local profile = DataService.getProfile(player)
		if profile then
			SupplyBook.of(profile).view = SupplyBook.cleanView(view)
		end
	end)
	SecurityService.listen("SaveSupplyCart", {
		capacity = 6,
		perSecond = 3,
		validate = function(lines: any, ...)
			return select("#", ...) == 0 and OrderLogic.parseCart(lines) ~= nil
		end,
	}, function(player: Player, raw: any)
		local profile = DataService.getProfile(player)
		local lines = OrderLogic.parseCart(raw)
		if profile and lines then
			SupplyBook.setCart(SupplyBook.of(profile), lines, function(id)
				return OrderLogic.buyable(Products.get(id))
			end)
		end
	end)
	-- O aparelho pode pedir o caderno antes de o perfil carregar (e o pedido é
	-- descartado): manda também quando o terreno entra, e ao trocar de perfil.
	EstateService.onMaterialized(function(player: Player)
		sync(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		busy[player] = nil
	end)
end

return SupplyService
