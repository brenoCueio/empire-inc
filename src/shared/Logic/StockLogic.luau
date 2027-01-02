--!strict
--[[
	StockLogic: depósito da loja e pedidos ao centro de distribuição (V0.3a).

	Módulo PURO (sem serviços do Roblox, sem require): recebe a configuração
	(Config/Products) por parâmetro e é testado com Lune.

	Estado salvo no perfil (profile.shop):
	  stock      = { [productId] = caixas no depósito }
	  deliveries = { [lotId] = { p = productId, b = caixas, due = os.time(), cost = $ } }
	  lotSeq     = contador de lotes (ids nunca se repetem)
	Compra por unidade: um lote pode trazer a última caixa incompleta
	(u = unidades do lote; sem u, todas as caixas são cheias) e um número de
	pedido (o). Caixas incompletas na doca e no veículo ficam em dockOpen e
	cargoOpen ({ [productId] = unidades }), como as sobras em partial.

	Regras:
	- Mercadoria só entra no estoque quando o lote chega à doca (deliverDue).
	- Cada lote é entregue UMA vez: sai de deliveries e entra em stock no mesmo passo.
	- Pedido só com doca construída e espaço livre (estoque + lotes a caminho).
]]

local StockLogic = {}

export type Delivery = {
	p: string,
	b: number, -- caixas (a incompleta conta como uma)
	due: number,
	cost: number,
	u: number?, -- unidades, quando a última caixa é incompleta
	o: number?, -- número do pedido
	d: string?, -- veículo do motorista
	s: number?, -- segundos da viagem (para o mapa)
}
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
			if config.DOCK_ITEMS[id] then
				dock = true
			end
		end
	end
	return total, dock
end

-- Junta unidades num lugar (cheias + caixa incompleta do mesmo produto).
-- Ao completar uma caixa, ela vira caixa cheia: nada se perde nem duplica.
function StockLogic.addUnits(
	full: { [string]: number },
	open: { [string]: number },
	id: string,
	units: number,
	perBox: number
)
	local total = (open[id] or 0) + units
	local boxes = total // perBox
	if boxes > 0 then
		full[id] = (full[id] or 0) + boxes
	end
	local rest = total - boxes * perBox
	open[id] = if rest > 0 then rest else nil
end

function StockLogic.openBoxes(open: { [string]: number }?): number
	local n = 0
	for _, units in open or {} do
		if units > 0 then
			n += 1
		end
	end
	return n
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
	-- Um pedido com vários produtos conta uma vez só no limite de pedidos.
	local seen: { [number]: boolean } = {}
	for _, d in shop.deliveries do
		boxes += d.b
		if d.o == nil then
			lots += 1
		elseif not seen[d.o] then
			seen[d.o] = true
			lots += 1
		end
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
	-- Item de receita (copo de açaí) é montado na estação, não comprado.
	if not product or product.recipe ~= nil or product.kit ~= nil then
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
	-- Caixas na picape, na área de recebimento e na mão também vão para o
	-- depósito: reservam espaço.
	if StockLogic.reserved(shop) + pendingBoxes + boxes > capacity then
		return false, "no_space", nil
	end
	local cost = StockLogic.orderCost(product, boxes, config)
	if cash < cost then
		return false, "no_funds", cost
	end
	return true, nil, cost
end

-- Tempo de entrega: cada porta de doca a mais descarrega em paralelo
-- (-15% por doca extra, até metade do tempo).
function StockLogic.deliverySeconds(layout: { [string]: any }, config: any): number
	local docks = 0
	for _, entry in layout do
		local id = type(entry) == "table" and entry.i
		if type(id) == "string" and config.DOCK_ITEMS[id] then
			docks += 1
		end
	end
	local k = math.max(0.5, 1 - 0.15 * math.max(0, docks - 1))
	return math.floor(config.DELIVERY_SECONDS * k + 0.5)
end

-- Registra o lote (chamar só DEPOIS de o pagamento ser aceito). Devolve o id.
function StockLogic.placeOrder(
	shop: Shop,
	productId: string,
	boxes: number,
	cost: number,
	now: number,
	config: any,
	seconds: number?
): string
	shop.lotSeq += 1
	local lotId = `L{shop.lotSeq}`
	shop.deliveries[lotId] = {
		p = productId,
		b = boxes,
		due = now + (seconds or config.DELIVERY_SECONDS),
		cost = cost,
	}
	return lotId
end

-- Entrega os lotes vencidos: tira de deliveries e põe na ÁREA DE RECEBIMENTO
-- da doca (uma vez só). De lá alguém leva caixa por caixa ao depósito.
function StockLogic.deliverDue(
	shop: Shop,
	now: number,
	products: any?
): { { lot: string, p: string, b: number, o: number? } }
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
		local any = shop :: any
		local product = products and products.get(d.p)
		if d.u and product and any.dock then
			any.dockOpen = any.dockOpen or {}
			StockLogic.addUnits(any.dock, any.dockOpen, d.p, d.u, product.unitsPerBox)
		elseif any.dock then
			any.dock[d.p] = (any.dock[d.p] or 0) + d.b
		else
			shop.stock[d.p] = (shop.stock[d.p] or 0) + d.b
		end
		table.insert(delivered, { lot = lotId, p = d.p, b = d.b, o = d.o })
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

-- Endereçamento do depósito (12.4): cada item de armazenamento ganha um
-- endereço (Corredor/Rack, 4 racks por corredor, na ordem dos itens) e as
-- caixas guardadas são distribuídas por zona de temperatura (seco, resfriado,
-- congelado) e produto, em ordem estável. A caixa aberta (sobra) fica no rack
-- do mesmo produto. Não muda o saldo salvo: é a posição física de cada caixa.
export type Slot = { p: string, n: number, open: number? }
export type RackPlan = { corridor: number, rack: number, boxes: number, slots: { Slot } }

local ZONE_ORDER: { [string]: number } = { dry = 1, cold = 2, frozen = 3 }

function StockLogic.zoneOf(product: any): string
	if product and product.display == "freezer" then
		return "frozen"
	elseif product and product.display == "fridge" then
		return "cold"
	end
	return "dry"
end

function StockLogic.addresses(
	storages: { { pid: string, capacity: number } },
	shop: any,
	products: any
): { [string]: RackPlan }
	local out: { [string]: RackPlan } = {}
	local racks: { { plan: RackPlan, capacity: number } } = {}
	for k, s in storages do
		local plan: RackPlan = {
			corridor = math.floor((k - 1) / 4) + 1,
			rack = (k - 1) % 4 + 1,
			boxes = 0,
			slots = {},
		}
		out[s.pid] = plan
		table.insert(racks, { plan = plan, capacity = s.capacity })
	end
	local ids: { string } = {}
	for id, n in shop.stock or {} do
		if n > 0 then
			table.insert(ids, id)
		end
	end
	for id, u in shop.partial or {} do
		if u > 0 and not (shop.stock and (shop.stock[id] or 0) > 0) then
			table.insert(ids, id)
		end
	end
	table.sort(ids, function(a: string, b: string): boolean
		local za = ZONE_ORDER[StockLogic.zoneOf(products.get(a))]
		local zb = ZONE_ORDER[StockLogic.zoneOf(products.get(b))]
		if za ~= zb then
			return za < zb
		end
		return a < b
	end)
	local r = 1
	for _, id in ids do
		local left = (shop.stock or {})[id] or 0
		local open = (shop.partial or {})[id]
		local placedOpen = false
		while (left > 0 or (open and not placedOpen)) and racks[r] do
			local rack = racks[r]
			local free = rack.capacity - rack.plan.boxes
			if free <= 0 then
				r += 1
				continue
			end
			local n = math.min(free, left)
			local slot: Slot = { p = id, n = n }
			left -= n
			rack.plan.boxes += n
			-- A caixa aberta vai junto da última fechada (ou sozinha, se couber).
			if open and not placedOpen and left == 0 and (n > 0 or free > 0) then
				slot.open = open
				placedOpen = true
				if n == 0 then
					rack.plan.boxes += 1
				end
			end
			table.insert(rack.plan.slots, slot)
		end
	end
	return out
end

-- Texto do endereço, por exemplo "A-03-02" (depósito, corredor, rack).
function StockLogic.addressCode(plan: RackPlan): string
	return string.format("A-%02d-%02d", plan.corridor, plan.rack)
end

local function whole(v: any, min: number): boolean
	return type(v) == "number" and v == math.floor(v) and v >= min and v < 1e9
end

-- Campos opcionais do lote (compra por unidade).
function StockLogic.isLotExtraValid(d: any): boolean
	return (d.u == nil or whole(d.u, 1))
		and (d.o == nil or whole(d.o, 1))
		and (d.s == nil or whole(d.s, 0))
end

-- Caixas incompletas salvas (dockOpen, cargoOpen): unidades inteiras.
function StockLogic.isOpenValid(open: any): boolean
	if open == nil then
		return true
	end
	if type(open) ~= "table" then
		return false
	end
	for k, v in open do
		if type(k) ~= "string" or not whole(v, 1) then
			return false
		end
	end
	return true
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
			or not StockLogic.isLotExtraValid(d)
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
	| "pickup_pending"
	| "no_funds"

function StockLogic.cargoBoxes(cargo: { [string]: number }): number
	local n = 0
	for _, b in cargo do
		n += b
	end
	return n
end

-- Caixas no veículo ativo, contando as incompletas.
function StockLogic.cargoCount(shop: any): number
	return StockLogic.cargoBoxes(shop.cargo or {}) + StockLogic.openBoxes(shop.cargoOpen)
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
		or boxes > StockLogic.PICKUP_ORDER_MAX
		or math.floor(boxes) ~= boxes
	then
		return false, "invalid_boxes", nil
	end
	local inTruck = StockLogic.cargoCount(shop)
	if inTruck >= vehicleCapacity then
		return false, "truck_full", nil
	end
	-- Pedido maior que a caçamba vira retirada em viagens; só um por vez.
	if inTruck + boxes > vehicleCapacity and shop.pickup ~= nil then
		return false, "pickup_pending", nil
	end
	local capacity, dock = StockLogic.capacity(layout, config)
	if not dock then
		return false, "no_dock", nil
	end
	if capacity <= 0 then
		return false, "no_storage", nil
	end
	local pendingBoxes = StockLogic.pending(shop)
	if StockLogic.reserved(shop) + pendingBoxes + boxes > capacity then
		return false, "no_space", nil
	end
	local cost = StockLogic.loadCost(product, boxes)
	if cash < cost then
		return false, "no_funds", cost
	end
	return true, nil, cost
end

-- Pedido de retirada (12.2): até 60 caixas pagas de uma vez; o que não
-- cabe na caçamba fica guardado no pedido (shop.pickup) e é retirado nas
-- próximas viagens sem cobrar de novo.
StockLogic.PICKUP_ORDER_MAX = 60

-- Chamar só DEPOIS de o pagamento ser aceito. Carrega o que cabe e guarda o
-- resto no pedido. Devolve quantas caixas foram para a caçamba agora.
function StockLogic.loadCargo(
	shop: any,
	productId: string,
	boxes: number,
	vehicleCapacity: number?,
	orderId: string?
): number
	local free = if vehicleCapacity
		then math.max(0, vehicleCapacity - StockLogic.cargoCount(shop))
		else boxes
	local now = math.min(boxes, free)
	if now > 0 then
		shop.cargo[productId] = (shop.cargo[productId] or 0) + now
	end
	if boxes > now then
		shop.pickup = { id = orderId or "", p = productId, n = boxes, got = now }
	end
	return now
end

-- Caixas pagas que ainda esperam no centro de distribuição.
function StockLogic.pickupLeft(shop: any): number
	local o = shop.pickup
	return if o then math.max(0, o.n - o.got) else 0
end

-- Retira o restante do pedido (o que couber). Não cobra. Devolve o número de
-- caixas carregadas agora; o pedido some quando tudo foi retirado.
function StockLogic.collectPickup(shop: any, vehicleCapacity: number): number
	local o = shop.pickup
	if not o then
		return 0
	end
	local free = math.max(0, vehicleCapacity - StockLogic.cargoCount(shop))
	local now = math.min(o.n - o.got, free)
	if now > 0 then
		shop.cargo[o.p] = (shop.cargo[o.p] or 0) + now
		o.got += now
	end
	if o.got >= o.n then
		shop.pickup = nil
	end
	return now
end

-- Pedidos do carrinho esperando no centro (pagos): shop.orders é uma lista de
--   { o = número, l = { { p = produto, u = unidades, g = já retiradas, c = un. por caixa } } }
-- c é guardado na compra, então a caixa paga não muda de tamanho depois.
function StockLogic.orderLeft(order: any): (number, number)
	local boxes, units = 0, 0
	for _, line in order.l do
		local left = line.u - line.g
		units += left
		boxes += math.ceil(left / line.c)
	end
	return boxes, units
end

-- Caixas pagas que ainda esperam no centro (pedidos do carrinho).
function StockLogic.ordersLeft(shop: any): number
	local boxes = 0
	for _, order in shop.orders or {} do
		boxes += (StockLogic.orderLeft(order))
	end
	return boxes
end

-- Carrega no veículo o que couber dos pedidos pagos, na ordem de compra,
-- caixa por caixa. Nunca cobra. Devolve caixas carregadas e os números dos
-- pedidos que terminaram de sair do centro.
function StockLogic.collectOrders(shop: any, vehicleCapacity: number): (number, { number })
	local moved = StockLogic.collectPickup(shop, vehicleCapacity)
	local done = {}
	shop.cargoOpen = shop.cargoOpen or {}
	local full = false
	while shop.orders and shop.orders[1] and not full do
		local order = shop.orders[1]
		for _, line in order.l do
			while line.g < line.u do
				if StockLogic.cargoCount(shop) >= vehicleCapacity then
					full = true
					break
				end
				local units = math.min(line.c, line.u - line.g)
				StockLogic.addUnits(shop.cargo, shop.cargoOpen, line.p, units, line.c)
				line.g += units
				moved += 1
			end
			if full then
				break
			end
		end
		if (StockLogic.orderLeft(order)) == 0 then
			table.insert(done, order.o)
			table.remove(shop.orders, 1)
		end
	end
	if shop.orders and #shop.orders == 0 then
		shop.orders = nil
	end
	return moved, done
end

function StockLogic.isOrdersValid(orders: any): boolean
	if orders == nil then
		return true
	end
	if type(orders) ~= "table" then
		return false
	end
	for _, order in orders do
		if type(order) ~= "table" or not whole(order.o, 1) or type(order.l) ~= "table" then
			return false
		end
		for _, line in order.l do
			if
				type(line) ~= "table"
				or type(line.p) ~= "string"
				or not whole(line.u, 1)
				or not whole(line.g, 0)
				or not whole(line.c, 1)
				or line.g > line.u
			then
				return false
			end
		end
	end
	return true
end

-- Confere o pedido de retirada salvo (12.2): inteiros, 0 <= got < n <= 60.
function StockLogic.isPickupValid(o: any): boolean
	if o == nil then
		return true
	end
	return type(o) == "table"
		and type(o.id) == "string"
		and type(o.p) == "string"
		and type(o.n) == "number"
		and type(o.got) == "number"
		and math.floor(o.n) == o.n
		and math.floor(o.got) == o.got
		and o.got >= 0
		and o.got < o.n
		and o.n <= StockLogic.PICKUP_ORDER_MAX
end

-- Estado visível do pedido de retirada: pago (nada retirado), em viagens
-- (parte retirada) ou nil (sem pedido; o resto segue como carga/doca/depósito).
function StockLogic.pickupState(shop: any): ("paid" | "partial")?
	local o = shop.pickup
	if not o then
		return nil
	end
	return if o.got == 0 then "paid" else "partial"
end

-- Descarrega a caçamba na área de recebimento da doca. Devolve { {p, b} }.
function StockLogic.unloadCargo(
	shop: any,
	_layout: { [string]: any },
	config: any
): { { p: string, b: number } }
	local ids = {}
	for id in shop.cargo do
		table.insert(ids, id)
	end
	table.sort(ids)
	local out = {}
	for _, id in ids do
		local n = shop.cargo[id]
		shop.cargo[id] = nil
		shop.dock[id] = (shop.dock[id] or 0) + n
		table.insert(out, { p = id, b = n })
	end
	local open: { string } = {}
	for id in shop.cargoOpen or {} do
		table.insert(open, id)
	end
	table.sort(open)
	for _, id in open do
		local units = shop.cargoOpen[id]
		local product = config.get(id)
		if product then
			shop.cargoOpen[id] = nil
			shop.dockOpen = shop.dockOpen or {}
			StockLogic.addUnits(shop.dock, shop.dockOpen, id, units, product.unitsPerBox)
			table.insert(out, { p = id, b = 1 })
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

-- ------------------------------------------------------------ caixas físicas
--[[
	shop.dock = { [productId] = caixas na área de recebimento }
	shop.hand = { p = productId, u = unidades } | nil  (caixa nas mãos do jogador)
	Fluxo: doca → (mão/estoquista) → depósito → (mão/repositor) → expositor.
]]

function StockLogic.dockBoxes(shop: any): number
	local n = 0
	for _, b in shop.dock or {} do
		n += b
	end
	return n + StockLogic.openBoxes(shop.dockOpen)
end

-- Caixas que já vão ocupar o depósito: guardadas, na doca, na picape, na mão.
function StockLogic.reserved(shop: any): number
	return StockLogic.stored(shop)
		+ StockLogic.dockBoxes(shop)
		+ StockLogic.cargoCount(shop)
		+ StockLogic.pickupLeft(shop)
		+ StockLogic.ordersLeft(shop)
		+ (if shop.hand then 1 else 0)
end

-- Pega uma caixa (da doca ou do depósito) com as mãos vazias.
function StockLogic.take(
	shop: any,
	from: string,
	productId: string,
	products: any
): (boolean, string?)
	if shop.hand then
		return false, "hands_full"
	end
	local product = products.get(productId)
	if not product then
		return false, "unknown_product"
	end
	-- Do depósito, a caixa aberta (sobra) sai antes das fechadas.
	local partial = shop.partial or {}
	if from ~= "dock" and (partial[productId] or 0) > 0 then
		shop.hand = { p = productId, u = partial[productId] }
		partial[productId] = nil
		return true, nil
	end
	-- Da doca também: a caixa incompleta sai primeiro.
	if from == "dock" and shop.dockOpen and (shop.dockOpen[productId] or 0) > 0 then
		shop.hand = { p = productId, u = shop.dockOpen[productId] }
		shop.dockOpen[productId] = nil
		return true, nil
	end
	local bucket = if from == "dock" then shop.dock else shop.stock
	if (bucket[productId] or 0) <= 0 then
		return false, "no_stock"
	end
	bucket[productId] -= 1
	if bucket[productId] <= 0 then
		bucket[productId] = nil
	end
	shop.hand = { p = productId, u = product.unitsPerBox }
	return true, nil
end

-- Guarda a caixa da mão no depósito (só caixa fechada e com espaço).
function StockLogic.store(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any
): (boolean, string?)
	local hand = shop.hand
	if not hand then
		return false, "empty_hands"
	end
	local product = products.get(hand.p)
	if not product then
		return false, "unknown_product"
	end
	-- Caixa aberta: as sobras juntam com a caixa aberta do mesmo produto; ao
	-- completar uma caixa ela vira caixa fechada.
	if hand.u < product.unitsPerBox then
		shop.partial = shop.partial or {}
		local total = (shop.partial[hand.p] or 0) + hand.u
		if total >= product.unitsPerBox then
			shop.stock[hand.p] = (shop.stock[hand.p] or 0) + 1
			total -= product.unitsPerBox
		end
		shop.partial[hand.p] = if total > 0 then total else nil
		shop.hand = nil
		return true, nil
	end
	local capacity = StockLogic.capacity(layout, config)
	if StockLogic.stored(shop) + 1 > capacity then
		return false, "no_space"
	end
	shop.stock[hand.p] = (shop.stock[hand.p] or 0) + 1
	shop.hand = nil
	return true, nil
end

-- Larga a caixa: fechada volta para a doca; aberta vai para as sobras do
-- depósito (nada se perde nem duplica).
function StockLogic.drop(shop: any, products: any)
	local hand = shop.hand
	if not hand then
		return
	end
	local product = products.get(hand.p)
	if product and hand.u == product.unitsPerBox then
		shop.dock[hand.p] = (shop.dock[hand.p] or 0) + 1
	elseif product then
		shop.partial = shop.partial or {}
		shop.partial[hand.p] = (shop.partial[hand.p] or 0) + hand.u
		while shop.partial[hand.p] >= product.unitsPerBox do
			shop.partial[hand.p] -= product.unitsPerBox
			shop.stock[hand.p] = (shop.stock[hand.p] or 0) + 1
		end
		if shop.partial[hand.p] <= 0 then
			shop.partial[hand.p] = nil
		end
	end
	shop.hand = nil
end

-- Funcionário estoquista: leva UMA caixa da doca ao depósito. Devolve o produto.
-- Próxima caixa que o estoquista levaria da doca ao depósito (sem mexer).
function StockLogic.stockerPlan(
	shop: any,
	layout: { [string]: any },
	config: any,
	urgent: { [string]: number }?,
	inFlight: { [string]: number }?
): string?
	-- inFlight: caixas que outro estoquista já carrega (não planeja a mesma).
	-- Prioridade (13.2 do prompt mestre): primeiro o que uma ordem espera
	-- (peças da oficina), depois o que acabou no depósito e está num
	-- expositor, depois o que tem menos caixas guardadas. Empate: id.
	local onShelf: { [string]: boolean } = {}
	for _, s in shop.shelves or {} do
		if type(s) == "table" and s.p then
			onShelf[s.p] = true
		end
	end
	for _, id in shop.assign or {} do
		onShelf[id] = true
	end
	local best: string? = nil
	local bestScore = -math.huge
	local carrying = 0
	for _, n in inFlight or {} do
		carrying += n
	end
	-- Depósito cheio: só a caixa incompleta ainda entra (junta com as sobras).
	local capacity = StockLogic.capacity(layout, config)
	local full = StockLogic.stored(shop) + carrying + 1 > capacity
	local open = shop.dockOpen or {}
	local waiting: { [string]: number } = {}
	if not full then
		for id, n in shop.dock do
			waiting[id] = n
		end
	end
	if capacity > 0 then
		for id, units in open do
			if units > 0 then
				waiting[id] = (waiting[id] or 0) + 1
			end
		end
	end
	for id, n in waiting do
		if n - (if inFlight then inFlight[id] or 0 else 0) > 0 then
			local stored = shop.stock[id] or 0
			local score = -stored
			if urgent and (urgent[id] or 0) > 0 then
				score += 1e6
			elseif stored == 0 and onShelf[id] then
				score += 1e5
			end
			if score > bestScore or (score == bestScore and best ~= nil and id < best) then
				best, bestScore = id, score
			end
		end
	end
	return best
end

-- Leva uma caixa do produto `id` da doca ao depósito (valida de novo).
function StockLogic.stockerApply(
	shop: any,
	layout: { [string]: any },
	config: any,
	id: string
): boolean
	local capacity = StockLogic.capacity(layout, config)
	local units = shop.dockOpen and shop.dockOpen[id] or 0
	local product = config.get(id)
	if units > 0 and product and capacity > 0 then
		shop.dockOpen[id] = nil
		shop.partial = shop.partial or {}
		StockLogic.addUnits(shop.stock, shop.partial, id, units, product.unitsPerBox)
		return true
	end
	if (shop.dock[id] or 0) < 1 then
		return false
	end
	if StockLogic.stored(shop) + 1 > capacity then
		return false
	end
	shop.dock[id] -= 1
	if shop.dock[id] <= 0 then
		shop.dock[id] = nil
	end
	shop.stock[id] = (shop.stock[id] or 0) + 1
	return true
end

function StockLogic.stockerMove(shop: any, layout: { [string]: any }, config: any): string?
	local id = StockLogic.stockerPlan(shop, layout, config)
	if id and StockLogic.stockerApply(shop, layout, config, id) then
		return id
	end
	return nil
end

function StockLogic.isHandValid(shop: any): boolean
	if type(shop.dock) ~= "table" then
		return false
	end
	for k, v in shop.dock do
		if type(k) ~= "string" or type(v) ~= "number" or v < 1 or math.floor(v) ~= v then
			return false
		end
	end
	local hand = shop.hand
	if hand ~= nil then
		if
			type(hand) ~= "table"
			or type(hand.p) ~= "string"
			or type(hand.u) ~= "number"
			or hand.u < 1
		then
			return false
		end
	end
	return true
end

return StockLogic
