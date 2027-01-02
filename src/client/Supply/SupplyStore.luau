--!strict
--[[
	SupplyStore: dados da tela do fornecedor (carrinho, modo de recebimento,
	caderno de compras e catálogo indexado). Não desenha nada.

	Carrinho, listas salvas e o último pedido ficam no perfil. Tudo aqui é
	prévia: o servidor refaz as contas.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local DriverLogic = require(ReplicatedStorage.Shared.Logic.DriverLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local SupplyIndex = require(ReplicatedStorage.Shared.Logic.SupplyIndex)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)

local SupplyStore = {}

export type Line = { p: string, u: number }

local cart: { Line } = {}
local listeners: { (what: string) -> () } = {}
local index: SupplyIndex.Index? = nil
local indexLocale = ""
local haveFor: any = nil
local have: { [string]: SupplyIndex.Have } = {}
local viewTimer = 0
local cartTimer = 0

SupplyStore.mode = "delivery" :: string
SupplyStore.view = { sort = nil :: string?, f = {} :: { string } }
SupplyStore.book = { no = 0, fav = {}, got = {}, sold = {}, lists = {}, last = {} } :: any
SupplyStore.syncedAt = os.clock()
SupplyStore.sending = false

function SupplyStore.t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

function SupplyStore.money(n: number): string
	return Format.money(n, ClientState.locale())
end

function SupplyStore.unitMoney(n: number): string
	return Format.unitMoney(n, ClientState.locale())
end

function SupplyStore.int(n: number): string
	return Format.integer(n, ClientState.locale())
end

function SupplyStore.clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

function SupplyStore.text(key: string, locale: string): string?
	return Strings.TABLES[locale][key]
end

-- `what`: "cart", "book", "view" ou "state".
function SupplyStore.subscribe(listener: (what: string) -> ())
	table.insert(listeners, listener)
end

local function changed(what: string)
	for _, listener in listeners do
		listener(what)
	end
end

function SupplyStore.index(): SupplyIndex.Index
	local locale = ClientState.locale()
	if not index or indexLocale ~= locale then
		index = SupplyIndex.build(Products, SupplyStore.text, locale)
		indexLocale = locale
	end
	return index :: SupplyIndex.Index
end

function SupplyStore.state(): any
	return ClientState.get() or {}
end

function SupplyStore.shop(): any
	return SupplyStore.state().shop or {}
end

function SupplyStore.vehicle(): any
	return SupplyStore.state().vehicle or {}
end

function SupplyStore.cash(): number
	return SupplyStore.state().personalCash or 0
end

-- Unidades do jogador por lugar; recalcula só quando chega estado novo.
function SupplyStore.have(): { [string]: SupplyIndex.Have }
	local state = ClientState.get()
	if state ~= haveFor then
		haveFor = state
		local s: any = state or {}
		have = SupplyIndex.have(s.shop or {}, s.store and s.store.shelves, s.vehicle, Products)
	end
	return have
end

function SupplyStore.owned(): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, entry in Territory.layout() do
		out[entry.i] = true
	end
	-- Longe do terreno os itens somem do mundo (streaming); o estado não.
	local state = SupplyStore.state()
	for _, shelf in (state.store and state.store.shelves) or {} do
		if shelf.i then
			out[shelf.i] = true
		end
	end
	return out
end

function SupplyStore.context(): SupplyIndex.Context
	local state = SupplyStore.state()
	local assigned: { [string]: boolean } = {}
	for _, s in (state.store and state.store.shelves) or {} do
		if s.assign then
			assigned[s.assign] = true
		end
	end
	return {
		book = SupplyStore.book,
		have = SupplyStore.have(),
		owned = SupplyStore.owned(),
		assigned = assigned,
		cash = SupplyStore.cash(),
		level = SupplyStore.shop().level or 1,
		store = Store,
	}
end

-- ------------------------------------------------------------------ carrinho

function SupplyStore.cart(): { Line }
	return cart
end

function SupplyStore.units(id: string): number
	for _, line in cart do
		if line.p == id then
			return line.u
		end
	end
	return 0
end

-- Guarda o carrinho no perfil logo depois da última mudança.
local function cartChanged()
	changed("cart")
	cartTimer += 1
	local mine = cartTimer
	task.delay(0.5, function()
		if mine == cartTimer then
			Net.fire("SaveSupplyCart", cart)
		end
	end)
end

-- Carrinho guardado no perfil substitui o da tela.
local function adoptCart(lines: any)
	cartTimer += 1 -- mudança pendente era do outro perfil
	table.clear(cart)
	for _, line in lines or {} do
		if SupplyStore.index().byId[line.p] then
			table.insert(cart, { p = line.p, u = line.u })
		end
	end
	changed("cart")
end

-- Define a quantidade (0 tira a linha). Devolve false se o carrinho encheu.
function SupplyStore.setUnits(id: string, units: number): boolean
	units = math.clamp(math.floor(units), 0, OrderLogic.MAX_UNITS)
	for n, line in cart do
		if line.p == id then
			if units == 0 then
				table.remove(cart, n)
			else
				line.u = units
			end
			cartChanged()
			return true
		end
	end
	if units == 0 then
		return true
	end
	if #cart >= OrderLogic.MAX_LINES then
		return false
	end
	table.insert(cart, { p = id, u = units })
	cartChanged()
	return true
end

function SupplyStore.clear()
	table.clear(cart)
	cartChanged()
end

-- Soma uma lista salva, o último pedido ou a reposição ao carrinho.
function SupplyStore.addLines(lines: { Line }): number
	local added = 0
	for _, line in lines do
		if
			SupplyStore.index().byId[line.p]
			and SupplyStore.setUnits(line.p, SupplyStore.units(line.p) + line.u)
		then
			added += 1
		end
	end
	return added
end

-- ------------------------------------------------------------------ pedido

function SupplyStore.activeVehicle(): any
	return Vehicles.get(SupplyStore.vehicle().active or "pickup") or Vehicles.PICKUP
end

-- Veículo que um motorista usaria agora (mesma regra do servidor), ou nil.
function SupplyStore.driverVehicle(): any?
	local shop, vehicle = SupplyStore.shop(), SupplyStore.vehicle()
	return DriverLogic.freeVehicle(
		{ drivers = shop.drivers, deliveries = shop.pending },
		{ owned = vehicle.owned or {}, active = vehicle.active },
		Vehicles
	)
end

function SupplyStore.quote(mode: string, lines: { Line }?): OrderLogic.Quote
	local vehicle = if mode == "driver"
		then SupplyStore.driverVehicle()
		else SupplyStore.activeVehicle()
	local opts: any = {
		vehicle = vehicle,
		driver = Vehicles.DRIVER,
		tripSeconds = if vehicle then DriverLogic.tripSeconds(vehicle, Vehicles.DRIVER) else 0,
		deliverySeconds = SupplyStore.shop().deliverySeconds,
	}
	local quote = OrderLogic.quote(lines or cart, mode, Products, opts)
	local rewards = SupplyStore.state().rewards
	if mode == "delivery" and OrderLogic.freeApplies(quote, rewards and rewards.free, Products) then
		opts.freeDelivery = true
		quote = OrderLogic.quote(lines or cart, mode, Products, opts)
	end
	return quote
end

-- Por que o pedido não sai (texto pronto), ou nil se está tudo certo.
function SupplyStore.problem(mode: string, quote: OrderLogic.Quote): string?
	local t = SupplyStore.t
	local shop = SupplyStore.shop()
	if #cart == 0 then
		return t("supply.cart.empty")
	elseif not shop.hasDock then
		return t("supply.needDock")
	elseif (shop.capacity or 0) <= 0 then
		return t("supply.needStorage")
	end
	for _, line in cart do
		local e = SupplyStore.index().byId[line.p]
		if e and e.product.unlockLevel > (shop.level or 1) then
			return t("supply.cart.locked", { name = e.title, level = e.product.unlockLevel })
		end
	end
	if mode == "driver" and not SupplyStore.driverVehicle() then
		return t("notify.supply.no_vehicle")
	elseif mode == "pickup" and #(shop.orders or {}) >= OrderLogic.MAX_WAITING then
		return t("notify.supply.too_many_waiting")
	elseif quote.boxes > (shop.free or 0) then
		return t("supply.cart.noSpace", { n = quote.boxes - (shop.free or 0) })
	elseif quote.total > SupplyStore.cash() then
		return t("supply.cart.noFunds", {
			amount = SupplyStore.money(quote.total - SupplyStore.cash()),
		})
	end
	return nil
end

function SupplyStore.setMode(mode: string)
	SupplyStore.mode = mode
	changed("cart")
end

function SupplyStore.send()
	if SupplyStore.sending or #cart == 0 then
		return
	end
	SupplyStore.sending = true
	Net.fire("PlaceOrder", SupplyStore.mode, cart)
	changed("cart")
	-- Sem resposta (pedido barrado pelo limite de toques): libera de novo.
	task.delay(4, function()
		if SupplyStore.sending then
			SupplyStore.sending = false
			changed("cart")
		end
	end)
end

-- ------------------------------------------------------------------ caderno

function SupplyStore.toggleFavorite(id: string)
	local on = not SupplyStore.book.fav[id]
	SupplyStore.book.fav[id] = if on then true else nil
	Net.fire("SupplyFavorite", id, on)
	changed("book")
end

-- Guarda ordem e filtros no perfil pouco depois da última mudança.
local function saveView()
	viewTimer += 1
	local mine = viewTimer
	task.delay(1.5, function()
		if mine == viewTimer then
			Net.fire("SaveSupplyView", { sort = SupplyStore.view.sort, f = SupplyStore.view.f })
		end
	end)
end

function SupplyStore.setSort(sort: string?)
	SupplyStore.view.sort = sort
	saveView()
	changed("view")
end

function SupplyStore.toggleFilter(key: string)
	local at = table.find(SupplyStore.view.f, key)
	if at then
		table.remove(SupplyStore.view.f, at)
	else
		table.insert(SupplyStore.view.f, key)
	end
	saveView()
	changed("view")
end

function SupplyStore.clearFilters()
	table.clear(SupplyStore.view.f)
	saveView()
	changed("view")
end

function SupplyStore.start(onPlaced: (mode: string, number: number) -> ())
	local loaded = false
	local test = false
	Net.remote("SupplySync").OnClientEvent:Connect(function(book: any)
		SupplyStore.book = book
		local swapped = loaded and (book.test == true) ~= test
		test = book.test == true
		-- Na entrada, o que o jogador já pôs no carrinho antes de o perfil
		-- chegar vale mais que o guardado.
		if swapped or (not loaded and #cart == 0) then
			adoptCart(book.cart)
		end
		if not loaded then
			loaded = true
			if type(book.view) == "table" then
				SupplyStore.view.sort = book.view.sort
				SupplyStore.view.f = table.clone(book.view.f or {})
				changed("view")
			end
		end
		changed("book")
	end)
	Net.remote("OrderPlaced").OnClientEvent:Connect(function(ok: any, mode: any, number: any)
		SupplyStore.sending = false
		if ok == true then
			table.clear(cart)
			cartChanged()
			onPlaced(mode, number)
		end
		changed("cart")
	end)
	ClientState.subscribe(function()
		SupplyStore.syncedAt = os.clock()
		changed("state")
	end)
	Net.fire("RequestSupply")
end

return SupplyStore
