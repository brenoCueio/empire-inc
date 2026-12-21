--!strict
--[[
	StockLogic: depósito da loja e pedidos ao centro de distribuição (V0.3a).

	Módulo PURO (sem serviços do Roblox, sem require): recebe a configuração
	(Config/Products) por parâmetro e é testado com Lune.

	Estado salvo no perfil (profile.shop):
	  stock      = { [productId] = caixas no depósito }
	  deliveries = { [lotId] = { p = productId, b = caixas, due = os.time(), cost = $ } }
	  lotSeq     = contador de lotes (ids nunca se repetem)

	Regras:
	- Mercadoria só entra no estoque quando o lote chega à doca (deliverDue).
	- Cada lote é entregue UMA vez: sai de deliveries e entra em stock no mesmo passo.
	- Pedido só com doca construída e espaço livre (estoque + lotes a caminho).
]]

local StockLogic = {}

export type Delivery = { p: string, b: number, due: number, cost: number }
export type Shop = {
	stock: { [string]: number },
	deliveries: { [string]: Delivery },
	lotSeq: number,
}

export type OrderError =
	"unknown_product"
	| "locked"
	| "invalid_boxes"
	| "no_dock"
	| "no_storage"
	| "no_space"
	| "too_many_lots"
	| "no_funds"

function StockLogic.newShop(): Shop
	return { stock = {}, deliveries = {}, lotSeq = 0 }
end

-- Capacidade (caixas) e presença de doca, a partir da planta do território.
function StockLogic.capacity(layout: { [string]: any }, config: any): (number, boolean)
	local total, dock = 0, false
	for _, entry in layout do
		local id = type(entry) == "table" and entry.i
		if type(id) == "string" then
			total += config.STORAGE[id] or 0
			if id == config.DOCK_ITEM then
				dock = true
			end
		end
	end
	return total, dock
end

function StockLogic.stored(shop: Shop): number
	local n = 0
	for _, boxes in shop.stock do
		n += boxes
	end
	return n
end

function StockLogic.pending(shop: Shop): (number, number)
	local boxes, lots = 0, 0
	for _, d in shop.deliveries do
		boxes += d.b
		lots += 1
	end
	return boxes, lots
end

-- Custo do pedido com entrega do fornecedor (arredonda para cima, inteiro).
function StockLogic.orderCost(product: any, boxes: number, config: any): number
	local base = product.boxCost * boxes
	return (base * (10000 + config.DELIVERY_MARKUP_BP) + 9999) // 10000
end

function StockLogic.validateOrder(
	shop: Shop,
	layout: { [string]: any },
	productId: any,
	boxes: any,
	level: number,
	cash: number,
	config: any
): (boolean, OrderError?, number?)
	local product = type(productId) == "string" and config.get(productId) or nil
	if not product then
		return false, "unknown_product", nil
	end
	if level < product.unlockLevel then
		return false, "locked", nil
	end
	if
		type(boxes) ~= "number"
		or boxes ~= boxes
		or boxes < 1
		or boxes > config.MAX_ORDER_BOXES
		or math.floor(boxes) ~= boxes
	then
		return false, "invalid_boxes", nil
	end
	local capacity, dock = StockLogic.capacity(layout, config)
	if not dock then
		return false, "no_dock", nil
	end
	if capacity <= 0 then
		return false, "no_storage", nil
	end
	local pendingBoxes, lots = StockLogic.pending(shop)
	if lots >= config.MAX_PENDING_LOTS then
		return false, "too_many_lots", nil
	end
	-- Caixas na picape também vão para o depósito: reservam espaço.
	local inTruck = StockLogic.cargoBoxes((shop :: any).cargo or {})
	if StockLogic.stored(shop) + pendingBoxes + inTruck + boxes > capacity then
		return false, "no_space", nil
	end
	local cost = StockLogic.orderCost(product, boxes, config)
	if cash < cost then
		return false, "no_funds", cost
	end
	return true, nil, cost
end

-- Registra o lote (chamar só DEPOIS de o pagamento ser aceito). Devolve o id.
function StockLogic.placeOrder(
	shop: Shop,
	productId: string,
	boxes: number,
	cost: number,
	now: number,
	config: any
): string
	shop.lotSeq += 1
	local lotId = `L{shop.lotSeq}`
	shop.deliveries[lotId] =
		{ p = productId, b = boxes, due = now + config.DELIVERY_SECONDS, cost = cost }
	return lotId
end

-- Entrega os lotes vencidos: tira de deliveries e soma no estoque (uma vez só).
function StockLogic.deliverDue(shop: Shop, now: number): { { lot: string, p: string, b: number } }
	local delivered = {}
	local ids = {}
	for lotId, d in shop.deliveries do
		if d.due <= now then
			table.insert(ids, lotId)
		end
	end
	table.sort(ids)
	for _, lotId in ids do
		local d = shop.deliveries[lotId]
		shop.deliveries[lotId] = nil
		shop.stock[d.p] = (shop.stock[d.p] or 0) + d.b
		table.insert(delivered, { lot = lotId, p = d.p, b = d.b })
	end
	return delivered
end

-- Ferramenta de teste: todos os lotes chegam agora.
function StockLogic.rushAll(shop: Shop, now: number)
	for _, d in shop.deliveries do
		d.due = math.min(d.due, now)
	end
end

-- Distribui as caixas guardadas pelos itens de armazenamento (para o visual).
-- storages: lista ordenada de { pid, capacity }; devolve { [pid] = caixas }.
function StockLogic.allocate(
	storages: { { pid: string, capacity: number } },
	total: number
): { [string]: number }
	local out = {}
	local left = total
	for _, s in storages do
		local n = math.min(s.capacity, math.max(0, left))
		out[s.pid] = n
		left -= n
	end
	return out
end

-- Confere o formato salvo (usado pelo ProfileSchema.validate via cópia própria).
function StockLogic.isValid(shop: any): boolean
	if type(shop) ~= "table" or type(shop.stock) ~= "table" or type(shop.deliveries) ~= "table" then
		return false
	end
	if
		type(shop.lotSeq) ~= "number"
		or shop.lotSeq < 0
		or math.floor(shop.lotSeq) ~= shop.lotSeq
	then
		return false
	end
	for k, v in shop.stock do
		if type(k) ~= "string" or type(v) ~= "number" or v < 0 or math.floor(v) ~= v then
			return false
		end
	end
	for k, d in shop.deliveries do
		if
			type(k) ~= "string"
			or type(d) ~= "table"
			or type(d.p) ~= "string"
			or type(d.b) ~= "number"
			or d.b < 1
			or type(d.due) ~= "number"
			or type(d.cost) ~= "number"
		then
			return false
		end
	end
	return true
end

-- ------------------------------------------------------------ picape (V0.3b)
--[[
	Carga da picape. Estado salvo no perfil (profile.shop):
	  cargo    = { [productId] = caixas na caçamba }
	  cargoSeq = contador de compras no centro (ids do livro-caixa nunca se repetem)

	- Compra no centro de distribuição pelo preço de tabela (boxCost × caixas).
	- Só carrega se couber na caçamba E no depósito depois (estoque + lotes a
	  caminho + carga + novas caixas ≤ capacidade): a descarga sempre cabe, a
	  menos que o jogador venda prateleiras no meio do caminho.
	- Descarga: move o que couber da caçamba para o estoque (uma vez só).
]]

export type LoadError =
	"unknown_product"
	| "locked"
	| "invalid_boxes"
	| "no_dock"
	| "no_storage"
	| "no_space"
	| "truck_full"
	| "no_funds"

function StockLogic.cargoBoxes(cargo: { [string]: number }): number
	local n = 0
	for _, b in cargo do
		n += b
	end
	return n
end

function StockLogic.loadCost(product: any, boxes: number): number
	return product.boxCost * boxes
end

function StockLogic.validateLoad(
	shop: any,
	layout: { [string]: any },
	productId: any,
	boxes: any,
	level: number,
	cash: number,
	vehicleCapacity: number,
	config: any
): (boolean, LoadError?, number?)
	local product = type(productId) == "string" and config.get(productId) or nil
	if not product then
		return false, "unknown_product", nil
	end
	if level < product.unlockLevel then
		return false, "locked", nil
	end
	if
		type(boxes) ~= "number"
		or boxes ~= boxes
		or boxes < 1
		or boxes > vehicleCapacity
		or math.floor(boxes) ~= boxes
	then
		return false, "invalid_boxes", nil
	end
	local inTruck = StockLogic.cargoBoxes(shop.cargo)
	if inTruck + boxes > vehicleCapacity then
		return false, "truck_full", nil
	end
	local capacity, dock = StockLogic.capacity(layout, config)
	if not dock then
		return false, "no_dock", nil
	end
	if capacity <= 0 then
		return false, "no_storage", nil
	end
	local pendingBoxes = StockLogic.pending(shop)
	if StockLogic.stored(shop) + pendingBoxes + inTruck + boxes > capacity then
		return false, "no_space", nil
	end
	local cost = StockLogic.loadCost(product, boxes)
	if cash < cost then
		return false, "no_funds", cost
	end
	return true, nil, cost
end

-- Chamar só DEPOIS de o pagamento ser aceito.
function StockLogic.loadCargo(shop: any, productId: string, boxes: number)
	shop.cargo[productId] = (shop.cargo[productId] or 0) + boxes
end

-- Move da caçamba para o estoque o que couber. Devolve { {p, b} } descarregado.
function StockLogic.unloadCargo(
	shop: any,
	layout: { [string]: any },
	config: any
): { { p: string, b: number } }
	local capacity = StockLogic.capacity(layout, config)
	local pendingBoxes = StockLogic.pending(shop)
	local free = capacity - StockLogic.stored(shop) - pendingBoxes
	local ids = {}
	for id in shop.cargo do
		table.insert(ids, id)
	end
	table.sort(ids)
	local out = {}
	for _, id in ids do
		if free <= 0 then
			break
		end
		local n = math.min(shop.cargo[id], free)
		if n > 0 then
			shop.cargo[id] -= n
			if shop.cargo[id] <= 0 then
				shop.cargo[id] = nil
			end
			shop.stock[id] = (shop.stock[id] or 0) + n
			free -= n
			table.insert(out, { p = id, b = n })
		end
	end
	return out
end

-- Confere o formato salvo.
function StockLogic.isCargoValid(shop: any): boolean
	if type(shop.cargo) ~= "table" then
		return false
	end
	if
		type(shop.cargoSeq) ~= "number"
		or shop.cargoSeq < 0
		or math.floor(shop.cargoSeq) ~= shop.cargoSeq
	then
		return false
	end
	for k, v in shop.cargo do
		if type(k) ~= "string" or type(v) ~= "number" or v < 1 or math.floor(v) ~= v then
			return false
		end
	end
	return true
end

return StockLogic
