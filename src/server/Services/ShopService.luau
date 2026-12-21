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
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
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
		state.shop = {
			stock = table.clone(shop.stock),
			stored = StockLogic.stored(shop),
			pendingBoxes = pendingBoxes,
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

	-- Ao entrar, entregas que venceram enquanto o jogador estava fora chegam.
	EstateService.onMaterialized(function(player: Player)
		ShopService.deliver(player)
		refreshVisual(player)
	end)

	task.spawn(function()
		local sinceVisual = 0
		while true do
			task.wait(1)
			sinceVisual += 1
			for _, player in Players:GetPlayers() do
				ShopService.deliver(player)
				if sinceVisual >= VISUAL_INTERVAL then
					refreshVisual(player)
				end
			end
			if sinceVisual >= VISUAL_INTERVAL then
				sinceVisual = 0
			end
		end
	end)
end

return ShopService
