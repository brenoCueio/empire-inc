--!strict
--[[
	ShopService: centro de distribuição e depósito do minimercado (V0.3a).
	Ver docs/V0.3_PLAN.md e GDD, "Logística física".

	- SupplyBuy(productId, boxes): pedido com entrega do fornecedor. O servidor
	  valida produto, quantidade, doca, espaço e caixa da LOJA (business:minimarket),
	  cobra pelo EconomyService e registra o lote no perfil.
	- A cada segundo, lotes vencidos chegam à doca e entram no estoque uma única
	  vez (StockLogic.deliverDue).
	- BusinessTransfer("fund" | "withdraw", amount): aporte e retirada entre a
	  carteira pessoal e o caixa da loja.
	- Visual: as caixas aparecem nos porta-paletes e paletes conforme o estoque.

	Loja (V0.3c/d):
	- StockShelf(pid, produto) e RestockAll(): caixas do depósito para os
	  expositores (ShopLogic.stockShelf / restockAll).
	- ShopOpen(aberta): abre se houver porta, caixa e produto exposto.
	- A cada segundo a simulação (ShopLogic.step) gera clientes; cada venda vira
	  "revenue" no caixa da loja pelo EconomyService. Os bonecos que andam pela
	  loja são só visuais (World/CustomerVisuals).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local CustomerVisuals = require(script.Parent.Parent.World.CustomerVisuals)
local BuildService = require(script.Parent.BuildService)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local ShopService = {}

local ACCOUNT = `business:{Products.BUSINESS_ID}`
local VISUAL_INTERVAL = 2

type Runtime = {
	costAcc: number,
	sim: ShopLogic.Sim,
	visuals: CustomerVisuals.Context,
	rng: () -> number,
}
local runtimes: { [Player]: Runtime } = {}

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function productName(id: string): string
	-- O cliente traduz: mandamos a chave com prefixo "@" (ver HudController).
	return `@product.{id}`
end

local function layoutOf(profile: any): { [string]: any }
	return profile.estate and profile.estate.layout or {}
end

-- Caixas visíveis nos porta-paletes e paletes, na ordem dos ids.
local function refreshVisual(player: Player)
	local profile = DataService.getProfile(player)
	local _, model = EstateService.territoryOf(player)
	local items = model and model:FindFirstChild("Items")
	if not profile or not items then
		return
	end
	local storages = {}
	local models: { [string]: Instance } = {}
	for _, child in items:GetChildren() do
		local itemId = child:GetAttribute("ItemId")
		local capacity = type(itemId) == "string" and Products.STORAGE[itemId]
		if capacity then
			table.insert(storages, { pid = child.Name, capacity = capacity })
			models[child.Name] = child
		end
	end
	table.sort(storages, function(a, b)
		return a.pid < b.pid
	end)
	-- Expositores: produto e unidades (o cliente mostra uma etiqueta).
	for _, child in items:GetChildren() do
		local itemId = child:GetAttribute("ItemId")
		if type(itemId) == "string" and Store.DISPLAYS[itemId] then
			local shelf = profile.shop.shelves[child.Name]
			local productId = if shelf and shelf.u > 0 then shelf.p else ""
			local units = if shelf then shelf.u else 0
			if child:GetAttribute("Product") ~= productId then
				child:SetAttribute("Product", productId)
			end
			if child:GetAttribute("Units") ~= units then
				child:SetAttribute("Units", units)
			end
			child:SetAttribute("Display", true)
		end
	end
	local allocation = StockLogic.allocate(storages, StockLogic.stored(profile.shop))
	for _, s in storages do
		local storage = models[s.pid]
		local boxes = allocation[s.pid] or 0
		if storage:GetAttribute("Boxes") ~= boxes then
			storage:SetAttribute("Boxes", boxes)
			local fill = boxes / s.capacity
			for _, part in storage:GetDescendants() do
				if part:IsA("BasePart") then
					local n = string.match(part.Name, "^Boxes(%d*)$")
					local wrap = part.Name == "Wrap"
					if n or wrap then
						-- Porta-paletes: nível 1 aparece com qualquer caixa, nível 2 acima da metade.
						local level = tonumber(n) or 1
						local visible = if level <= 1 then boxes > 0 else fill > 0.5
						part.Transparency = if visible then (if wrap then 0.5 else 0) else 1
						part.CanCollide = visible and not wrap
						part.CastShadow = visible
					end
				end
			end
		end
	end
end

local function order(player: Player, productId: string, boxes: number)
	local profile = DataService.getProfile(player)
	if not profile or not EstateService.territoryId(player) then
		return
	end
	local shop = profile.shop
	local business = profile.businesses[Products.BUSINESS_ID]
	local cash = business and business.cash or 0
	local ok, err, cost = StockLogic.validateOrder(
		shop,
		layoutOf(profile),
		productId,
		boxes,
		profile.progression.level,
		cash,
		Products
	)
	if not ok then
		notify(player, `notify.supply.{err}`, { amount = cost })
		return
	end
	local paid = EconomyService.transact(player, {
		id = `order_{player.UserId}_{shop.lotSeq + 1}`,
		from = ACCOUNT,
		amount = cost :: number,
		reason = "supply.order",
		category = "expense",
	})
	if not paid then
		notify(player, "notify.supply.no_funds", { amount = cost })
		return
	end
	StockLogic.placeOrder(shop, productId, boxes, cost :: number, os.time(), Products)
	notify(player, "notify.supply.ordered", {
		boxes = boxes,
		name = productName(productId),
		amount = cost,
		min = Products.DELIVERY_SECONDS // 60,
	})
	StateService.markDirty(player)
end

local function transfer(player: Player, direction: string, amount: number?)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local business = profile.businesses[Products.BUSINESS_ID]
	if not business then
		return
	end
	local value = if direction == "withdraw" then business.cash else amount
	if type(value) ~= "number" or value < 1 then
		return
	end
	local ok = EconomyService.transact(player, {
		from = if direction == "fund" then "personal" else ACCOUNT,
		to = if direction == "fund" then ACCOUNT else "personal",
		amount = value,
		reason = if direction == "fund" then "business.fund" else "business.withdraw",
		category = "transfer",
	})
	if ok then
		notify(
			player,
			if direction == "fund" then "notify.business.funded" else "notify.business.withdrawn",
			{
				amount = value,
			}
		)
	else
		notify(player, "notify.noFunds")
	end
end

-- ----------------------------------------------------------------- loja

local function territoryEntry(player: Player): any?
	return EstateService.territoryOf(player)
end

-- Pontos por onde os clientes andam (porta, prateleiras, caixas).
local function computePoints(player: Player, profile: any): CustomerVisuals.Points?
	local territory = territoryEntry(player)
	if not territory then
		return nil
	end
	local layout = layoutOf(profile)
	local function cframe(pid: string): (CFrame?, number)
		local entry = layout[pid]
		local item = entry and Catalog.get(entry.i)
		local cf = entry and BuildService.itemCFrame(territory, entry)
		return cf, if item then item.d * Estate.CELL else Estate.CELL
	end
	local shelves: { [string]: Vector3 } = {}
	local sum, count = Vector3.zero, 0
	for _, d in ShopLogic.displays(layout, Store) do
		local cf, depth = cframe(d.pid)
		if cf then
			local p = (cf * CFrame.new(0, 0, depth / 2 + 2)).Position
			shelves[d.pid] = p
			sum += p
			count += 1
		end
	end
	local lanes = {}
	local pids = {}
	for pid, entry in layout do
		if type(entry) == "table" and Store.CHECKOUTS[entry.i] then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	for _, pid in pids do
		local cf, depth = cframe(pid)
		if cf then
			table.insert(lanes, (cf * CFrame.new(0, 0, depth / 2 + 2)).Position)
		end
	end
	local doors = {}
	for pid, entry in layout do
		if type(entry) == "table" and Store.DOORS[entry.i] and (entry.f or 0) == 0 then
			table.insert(doors, pid)
		end
	end
	table.sort(doors)
	if #doors == 0 or count == 0 then
		return nil
	end
	local center = sum / count
	local cf, depth = cframe(doors[1])
	if not cf then
		return nil
	end
	local a = (cf * CFrame.new(0, 0, -depth / 2 + 3)).Position
	local b = (cf * CFrame.new(0, 0, -depth / 2 - 3)).Position
	local inside, outside = a, b
	if (b - center).Magnitude < (a - center).Magnitude then
		inside, outside = b, a
	end
	local out = outside - inside
	local street = outside + (if out.Magnitude > 0 then out.Unit else Vector3.zero) * 10
	return { street = street, outside = outside, inside = inside, shelves = shelves, lanes = lanes }
end

-- Gerador aleatório da simulação (Random do Roblox; math.random no Lune).
local function newRng(): () -> number
	local ok, r = pcall(function()
		return Random.new()
	end)
	if ok and r then
		return function()
			return r:NextNumber()
		end
	end
	return math.random
end

local function runtimeOf(player: Player): Runtime?
	local rt = runtimes[player]
	if rt then
		return rt
	end
	local _, model = EstateService.territoryOf(player)
	if not model then
		return nil
	end
	rt = {
		costAcc = 0,
		sim = ShopLogic.newSim(),
		visuals = CustomerVisuals.new(model),
		rng = newRng(),
	}
	runtimes[player] = rt
	return rt
end

local function dropRuntime(player: Player)
	local rt = runtimes[player]
	if rt then
		runtimes[player] = nil
		ShopLogic.closeAll(rt.sim)
		CustomerVisuals.destroy(rt.visuals)
	end
end

local function stockShelf(player: Player, pid: string, productId: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local ok, err, units =
		ShopLogic.stockShelf(profile.shop, layoutOf(profile), pid, productId, Products, Store)
	if ok then
		notify(player, "notify.shop.stocked", { units = units, name = productName(productId) })
	else
		notify(player, `notify.shop.{err}`, { name = productName(productId) })
	end
	refreshVisual(player)
	StateService.markDirty(player)
end

local function restockAll(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local units = ShopLogic.restockAll(profile.shop, layoutOf(profile), Products, Store)
	notify(
		player,
		if units > 0 then "notify.shop.restocked" else "notify.shop.nothingToRestock",
		{ units = units }
	)
	refreshVisual(player)
	StateService.markDirty(player)
end

local function setOpen(player: Player, open: boolean)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	if open then
		local ok, req = ShopLogic.requirements(shop, layoutOf(profile), Store)
		if not ok then
			local missing = if not req.door
				then "door"
				elseif not req.checkout then "checkout"
				else "stocked"
			notify(player, `notify.shop.need.{missing}`)
			return
		end
	end
	shop.open = open
	notify(player, if open then "notify.shop.opened" else "notify.shop.closed")
	StateService.markDirty(player)
end

local function setPrice(player: Player, productId: string, pct: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	if ShopLogic.setPrice(profile.shop, productId, pct, Products, Store) then
		StateService.markDirty(player)
	end
end

local function simulate(player: Player, dt: number)
	local profile = DataService.getProfile(player)
	if not profile or not EstateService.territoryId(player) then
		return
	end
	local shop = profile.shop
	local layout = layoutOf(profile)
	ShopLogic.reconcile(shop, layout, Products, Store)
	if shop.open and not ShopLogic.requirements(shop, layout, Store) then
		shop.open = false
		notify(player, "notify.shop.autoClosed")
		StateService.markDirty(player)
	end
	local rt = runtimeOf(player)
	if not rt then
		return
	end
	-- Hortifrúti estraga (mesmo com a loja fechada).
	for _, s in ShopLogic.spoil(shop, os.time(), Products, Store) do
		notify(player, "notify.shop.spoiled", { units = s.lost, name = productName(s.p) })
		StateService.markDirty(player)
	end
	-- Custos de funcionamento: a cada minuto aberto.
	if shop.open then
		rt.costAcc += dt
		if rt.costAcc >= 60 then
			rt.costAcc -= 60
			local cost = ShopLogic.openCostPerMinute(layout, Store)
			local paid = EconomyService.transact(player, {
				from = ACCOUNT,
				amount = cost,
				reason = "shop.upkeep",
				category = "expense",
			})
			if not paid then
				shop.open = false
				notify(player, "notify.shop.noCashClosed", { amount = cost })
				StateService.markDirty(player)
			end
		end
	end
	if not shop.open and #rt.sim.customers == 0 then
		return
	end
	local events = ShopLogic.step(rt.sim, shop, layout, dt, rt.rng, Products, Store)
	local changed = false
	for _, e in events do
		if e.kind == "arrive" then
			shop.stats.customers += 1
			CustomerVisuals.spawn(rt.visuals, e.id)
		elseif e.kind == "shop" then
			CustomerVisuals.shop(rt.visuals, e.id, e.shelves or {})
		elseif e.kind == "queue" then
			CustomerVisuals.queue(rt.visuals, e.id, #rt.sim.queue)
		elseif e.kind == "pay" then
			local lane = 1
			for l, id in rt.sim.lanes do
				if id == e.id then
					lane = l
				end
			end
			CustomerVisuals.pay(rt.visuals, e.id, lane)
		elseif e.kind == "sale" then
			local amount = e.amount or 0
			if amount > 0 then
				local sold = EconomyService.transact(player, {
					id = `sale_{player.UserId}_{shop.stats.sales + 1}`,
					to = ACCOUNT,
					amount = amount,
					reason = "shop.sale",
					category = "revenue",
				})
				if sold then
					shop.stats.sales += 1
					shop.stats.units += e.units or 0
					local ups = ShopLogic.addXp(
						shop,
						Store.XP_PER_SALE + (e.units or 0) * Store.XP_PER_UNIT,
						Store
					)
					if ups > 0 then
						notify(player, "notify.shop.levelUp", { level = shop.level })
					end
				end
			end
			ShopLogic.addRating(shop, e.stars or 5, Store)
			CustomerVisuals.leave(rt.visuals, e.id)
			changed = true
		elseif e.kind == "abandon" then
			shop.stats.lost += 1
			ShopLogic.addRating(shop, e.stars or 1, Store)
			CustomerVisuals.leave(rt.visuals, e.id)
			changed = true
		elseif e.kind == "leave" then
			CustomerVisuals.remove(rt.visuals, e.id)
		end
	end
	if changed then
		StateService.markDirty(player)
		refreshVisual(player)
	end
end

-- Entrega os lotes vencidos de um jogador. Devolve quantos chegaram.
function ShopService.deliver(player: Player): number
	local profile = DataService.getProfile(player)
	if not profile then
		return 0
	end
	local delivered = StockLogic.deliverDue(profile.shop, os.time())
	for _, d in delivered do
		notify(player, "notify.supply.delivered", { boxes = d.b, name = productName(d.p) })
	end
	if #delivered > 0 then
		StateService.markDirty(player)
		refreshVisual(player)
	end
	return #delivered
end

-- Ferramenta de teste: abastece a loja demo para jogar na hora. Usa o mesmo
-- caminho do jogo (aporte de teste no caixa da loja, pedidos validados,
-- entrega e reposição); só pula a espera dos 5 minutos.
function ShopService.devStock(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	EconomyService.transact(player, {
		to = ACCOUNT,
		amount = 5_000,
		reason = "devtools.stock",
		category = "admin",
	})
	for _, id in { "soda_can", "water_bottle", "juice_box", "pasta", "cookies", "rice_bag" } do
		order(player, id, 4)
	end
	StockLogic.rushAll(profile.shop, os.time())
	ShopService.deliver(player)
	restockAll(player)
end

-- Atualiza o visual do depósito e dos expositores (ex.: depois da picape descarregar).
function ShopService.refresh(player: Player)
	refreshVisual(player)
end

-- Testes de integração: avança a simulação da loja sem esperar o relógio.
function ShopService._simulate(player: Player, dt: number)
	simulate(player, dt)
end

-- Ferramenta de teste (DevToolsService): todos os pedidos chegam agora.
function ShopService.devRush(player: Player)
	local profile = DataService.getProfile(player)
	if profile then
		StockLogic.rushAll(profile.shop, os.time())
		ShopService.deliver(player)
	end
end

function ShopService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local shop = profile.shop
		local capacity, dock = StockLogic.capacity(layoutOf(profile), Products)
		local pendingBoxes = StockLogic.pending(shop)
		local now = os.time()
		local pending = {}
		for lot, d in shop.deliveries do
			table.insert(pending, { lot = lot, p = d.p, b = d.b, eta = math.max(0, d.due - now) })
		end
		table.sort(pending, function(a, b)
			return a.eta < b.eta
		end)
		local layout = layoutOf(profile)
		local ready, req = ShopLogic.requirements(shop, layout, Store)
		local rt = runtimes[player]
		local shelves = {}
		for _, d in ShopLogic.displays(layout, Store) do
			local s = shop.shelves[d.pid]
			table.insert(shelves, {
				pid = d.pid,
				kind = d.kind,
				capacity = d.units,
				p = if s and s.u > 0 then s.p else nil,
				u = if s then s.u else 0,
			})
		end
		local prices = {}
		for _, p in Products.LIST do
			prices[p.id] =
				{ pct = ShopLogic.pricePct(shop, p.id), price = ShopLogic.unitPrice(shop, p) }
		end
		state.store = {
			open = shop.open,
			level = shop.level,
			xp = shop.xp,
			xpNext = ShopLogic.xpForLevel(shop.level),
			prices = prices,
			ready = ready,
			req = req,
			rating = shop.rating.avg,
			ratings = shop.rating.n,
			stats = table.clone(shop.stats),
			customers = if rt then #rt.sim.customers else 0,
			queue = if rt then #rt.sim.queue else 0,
			arrivals = ShopLogic.arrivalsPerMinute(shop, Store),
			checkouts = ShopLogic.checkouts(layout, Store),
			upkeep = ShopLogic.openCostPerMinute(layout, Store),
			shelves = shelves,
		}
		state.shop = {
			stock = table.clone(shop.stock),
			stored = StockLogic.stored(shop),
			pendingBoxes = pendingBoxes + StockLogic.cargoBoxes(shop.cargo),
			capacity = capacity,
			hasDock = dock,
			pending = pending,
			level = profile.progression.level,
		}
	end)
end

function ShopService.start()
	SecurityService.listen("SupplyBuy", {
		capacity = 6,
		perSecond = 2,
		validate = function(productId: any, boxes: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and Validate.integer(boxes, 1, Products.MAX_ORDER_BOXES)
		end,
	}, order)

	SecurityService.listen("BusinessTransfer", {
		capacity = 6,
		perSecond = 2,
		validate = function(direction: any, amount: any, ...)
			if select("#", ...) > 0 then
				return false
			end
			if direction == "withdraw" then
				return amount == nil
			end
			return direction == "fund" and Validate.integer(amount, 1, 1_000_000_000)
		end,
	}, transfer)

	SecurityService.listen("StockShelf", {
		capacity = 10,
		perSecond = 4,
		validate = function(pid: any, productId: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(pid, 32)
				and Validate.identifier(productId, 32)
		end,
	}, stockShelf)

	SecurityService.listen("SetPrice", {
		capacity = 12,
		perSecond = 6,
		validate = function(productId: any, pct: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and ShopLogic.validPrice(pct, Store)
		end,
	}, setPrice)

	SecurityService.listen("RestockAll", {
		capacity = 3,
		perSecond = 1,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, restockAll)

	SecurityService.listen("ShopOpen", {
		capacity = 4,
		perSecond = 1,
		validate = function(open: any, ...)
			return select("#", ...) == 0 and Validate.boolean(open)
		end,
	}, setOpen)

	EstateService.onReleased(function(player: Player)
		dropRuntime(player)
	end)
	Players.PlayerRemoving:Connect(dropRuntime)

	-- Ao entrar, entregas que venceram enquanto o jogador estava fora chegam.
	EstateService.onMaterialized(function(player: Player)
		ShopService.deliver(player)
		refreshVisual(player)
	end)

	-- Laço da loja. O tempo de simulação é o tempo REAL decorrido (o Studio e
	-- servidores lentos podem demorar mais de 1 s por volta); assim custos por
	-- minuto e chegada de clientes não ficam para trás.
	task.spawn(function()
		local sinceVisual = 0
		local last = os.clock()
		local slowWarned = false
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = math.clamp(now - last, 0, 5)
			last = now
			sinceVisual += dt
			local visual = sinceVisual >= VISUAL_INTERVAL
			if visual then
				sinceVisual = 0
			end
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(function()
					ShopService.deliver(player)
					simulate(player, dt)
					if visual then
						refreshVisual(player)
						local rt = runtimes[player]
						local profile = DataService.getProfile(player)
						if rt and profile then
							CustomerVisuals.setPoints(rt.visuals, computePoints(player, profile))
						end
					end
				end)
				if not ok then
					warn(`[ShopService] loja de {player.UserId}: {err}`)
				end
			end
			local spent = os.clock() - now
			if spent > 0.5 and not slowWarned then
				slowWarned = true
				warn(`[ShopService] volta da loja demorou {math.floor(spent * 1000)} ms`)
			end
		end
	end)
end

return ShopService
