--!strict
--[[
	OrderLogic: compra por UNIDADE no fornecedor, com carrinho (V50).

	O jogador pede unidades; o jogo converte em caixas físicas: caixas cheias
	e, se sobrar, uma caixa incompleta (17 un. com 12 por caixa = 1 cheia + 1
	com 5). Paga exatamente as unidades pedidas, arredondando cada linha para
	cima no dólar inteiro (o dinheiro do jogo é inteiro). Para caixas cheias o
	valor é igual ao de antes.

	Três modos:
	  pickup   = o jogador busca: preço de tabela
	  driver   = motorista contratado busca: preço de tabela + salário da viagem
	  delivery = o fornecedor entrega: acréscimo de DELIVERY_MARKUP_BP

	O cliente usa as mesmas contas só para mostrar. Quem cobra é o servidor,
	que refaz tudo a partir dos ids e das quantidades. Módulo PURO.
]]

local StockLogic: any = if script ~= nil
	then require(script.Parent.StockLogic)
	else (require :: any)("./StockLogic")

local OrderLogic = {}

export type Line = { p: string, u: number }
export type Mode = "pickup" | "driver" | "delivery"
export type Vehicle = { capacity: number, maxSpeed: number }
export type LineQuote = {
	p: string,
	u: number,
	boxes: number,
	goods: number,
	freight: number,
}
export type Quote = {
	lines: { LineQuote },
	products: number,
	units: number,
	boxes: number,
	trips: number,
	goods: number,
	freight: number,
	total: number,
	revenue: number,
	profit: number,
	seconds: number,
}

OrderLogic.MODES = table.freeze({ "pickup", "driver", "delivery" })
OrderLogic.MAX_LINES = 40
OrderLogic.MAX_UNITS = 5000 -- por produto em um pedido
OrderLogic.MAX_WAITING = 5 -- pedidos pagos esperando retirada

function OrderLogic.buyable(product: any): boolean
	return product ~= nil and product.recipe == nil and product.kit == nil
end

-- Caixas físicas de uma quantidade: cheias, unidades da incompleta e total.
function OrderLogic.split(units: number, perBox: number): (number, number, number)
	local full = units // perBox
	local rest = units - full * perBox
	return full, rest, full + (if rest > 0 then 1 else 0)
end

-- Preço de tabela de uma quantidade, para cima no dólar inteiro.
function OrderLogic.goods(product: any, units: number): number
	return (product.boxCost * units + product.unitsPerBox - 1) // product.unitsPerBox
end

-- Preço de compra de uma unidade (pode ter centavos; só para mostrar).
function OrderLogic.unitCost(product: any): number
	return product.boxCost / product.unitsPerBox
end

-- Lucro bruto por unidade e margem (0 a 1) no preço tabelado.
function OrderLogic.profit(product: any): (number, number)
	local gain = product.refPrice - OrderLogic.unitCost(product)
	return gain, if product.refPrice > 0 then gain / product.refPrice else 0
end

local function delivered(product: any, units: number, markup: number): number
	local per = product.unitsPerBox * 10000
	return (product.boxCost * units * (10000 + markup) + per - 1) // per
end

-- Confere as linhas vindas do cliente e devolve uma cópia limpa, ou nil.
function OrderLogic.parse(raw: any): { Line }?
	if type(raw) ~= "table" then
		return nil
	end
	local count = 0
	for _ in raw do
		count += 1
		if count > OrderLogic.MAX_LINES then
			return nil
		end
	end
	if count == 0 or #raw ~= count then
		return nil
	end
	local out: { Line } = {}
	local seen: { [string]: boolean } = {}
	for n = 1, count do
		local line = raw[n]
		if type(line) ~= "table" then
			return nil
		end
		local p, u = line.p, line.u
		if
			type(p) ~= "string"
			or #p > 64
			or seen[p]
			or type(u) ~= "number"
			or u ~= math.floor(u)
			or u < 1
			or u > OrderLogic.MAX_UNITS
		then
			return nil
		end
		seen[p] = true
		table.insert(out, { p = p, u = u })
	end
	return out
end

-- Carrinho para guardar: como o pedido, mas pode estar vazio.
function OrderLogic.parseCart(raw: any): { Line }?
	if type(raw) == "table" and next(raw) == nil then
		return {}
	end
	return OrderLogic.parse(raw)
end

export type QuoteOptions = {
	vehicle: Vehicle?, -- pickup e driver
	driver: any?, -- Vehicles.DRIVER
	tripSeconds: number?, -- driver: uma viagem
	deliverySeconds: number?,
	freeDelivery: boolean?,
}

-- Conta completa do pedido. Linhas de produto desconhecido são ignoradas
-- (validate recusa antes).
function OrderLogic.quote(lines: { Line }, mode: string, products: any, opts: QuoteOptions): Quote
	local out: Quote = {
		lines = {},
		products = 0,
		units = 0,
		boxes = 0,
		trips = 1,
		goods = 0,
		freight = 0,
		total = 0,
		revenue = 0,
		profit = 0,
		seconds = 0,
	}
	local markup = if mode == "delivery" and not opts.freeDelivery
		then products.DELIVERY_MARKUP_BP
		else 0
	for _, line in lines do
		local product = products.get(line.p)
		if product then
			local _, _, boxes = OrderLogic.split(line.u, product.unitsPerBox)
			local goods = OrderLogic.goods(product, line.u)
			local freight = delivered(product, line.u, markup) - goods
			table.insert(
				out.lines,
				{ p = line.p, u = line.u, boxes = boxes, goods = goods, freight = freight }
			)
			out.products += 1
			out.units += line.u
			out.boxes += boxes
			out.goods += goods
			out.freight += freight
			out.revenue += product.refPrice * line.u
		end
	end
	if mode ~= "delivery" and opts.vehicle then
		out.trips = math.max(1, math.ceil(out.boxes / opts.vehicle.capacity))
	end
	if mode == "driver" then
		local trip = opts.tripSeconds or 0
		out.seconds = trip * out.trips
		local salary = if opts.driver then opts.driver.salary else 0
		out.freight = math.ceil(salary * out.seconds / 60)
	elseif mode == "delivery" then
		out.seconds = opts.deliverySeconds or products.DELIVERY_SECONDS
	end
	out.total = out.goods + out.freight
	out.profit = out.revenue - out.total
	return out
end

-- Entrega grátis (recompensa): vale para um pedido de até MAX_ORDER_BOXES,
-- o mesmo limite de quando ela foi criada.
function OrderLogic.freeApplies(quote: Quote, free: number?, products: any): boolean
	return (free or 0) > 0 and quote.boxes > 0 and quote.boxes <= products.MAX_ORDER_BOXES
end

-- Número do pedido como aparece na tela: "00452".
function OrderLogic.code(number: number): string
	return string.format("%05d", number)
end

export type OrderError =
	"unknown_product"
	| "locked"
	| "invalid"
	| "no_dock"
	| "no_storage"
	| "no_space"
	| "too_many_lots"
	| "too_many_waiting"
	| "no_funds"

-- Regras do pedido (sem dinheiro: o total depende do modo e vem do quote).
-- Devolve o erro e o produto que causou, quando houver.
function OrderLogic.validate(
	shop: any,
	layout: { [string]: any },
	lines: { Line },
	mode: string,
	level: number,
	products: any
): (OrderError?, string?)
	if not table.find(OrderLogic.MODES :: any, mode) or #lines == 0 then
		return "invalid", nil
	end
	local boxes = 0
	for _, line in lines do
		local product = products.get(line.p)
		if not OrderLogic.buyable(product) then
			return "unknown_product", line.p
		end
		if level < (product.unlockLevel or 1) then
			return "locked", line.p
		end
		local _, _, n = OrderLogic.split(line.u, product.unitsPerBox)
		boxes += n
	end
	local capacity, dock = StockLogic.capacity(layout, products)
	if not dock then
		return "no_dock", nil
	end
	if capacity <= 0 then
		return "no_storage", nil
	end
	local pending, lots = StockLogic.pending(shop)
	if mode == "pickup" then
		if #(shop.orders or {}) >= OrderLogic.MAX_WAITING then
			return "too_many_waiting", nil
		end
	elseif lots >= products.MAX_PENDING_LOTS then
		return "too_many_lots", nil
	end
	if StockLogic.reserved(shop) + pending + boxes > capacity then
		return "no_space", nil
	end
	return nil, nil
end

-- Divide o total pago por negócio (relatórios). A soma bate com quote.total;
-- o salário do motorista vai para `main`.
function OrderLogic.byBusiness(quote: Quote, products: any, main: string): { [string]: number }
	local out: { [string]: number } = {}
	local sum = 0
	for _, line in quote.lines do
		local id = products.businessOf(line.p)
		out[id] = (out[id] or 0) + line.goods + line.freight
		sum += line.goods + line.freight
	end
	if quote.total > sum then
		out[main] = (out[main] or 0) + quote.total - sum
	end
	return out
end

-- Grava o pedido entregue pelo fornecedor: um lote por produto, mesma chegada.
function OrderLogic.placeDelivery(
	shop: any,
	quote: Quote,
	number: number,
	now: number,
	seconds: number
)
	for _, line in quote.lines do
		shop.lotSeq += 1
		shop.deliveries[`L{shop.lotSeq}`] = {
			p = line.p,
			b = line.boxes,
			u = line.u,
			due = now + seconds,
			cost = line.goods + line.freight,
			o = number,
			s = seconds,
		}
	end
end

-- Grava o pedido do motorista: as caixas enchem o veículo na ordem do
-- carrinho e cada viagem chega depois da anterior.
function OrderLogic.placeDriver(
	shop: any,
	quote: Quote,
	number: number,
	now: number,
	vehicleId: string,
	capacity: number,
	tripSeconds: number,
	products: any
)
	local trip, free = 1, capacity
	for _, line in quote.lines do
		local per = products.get(line.p).unitsPerBox
		local left, paid = line.u, line.goods
		while left > 0 do
			if free == 0 then
				trip += 1
				free = capacity
			end
			local units = math.min(left, free * per)
			local boxes = math.ceil(units / per)
			local cost = if units == left then paid else paid * units // left
			shop.lotSeq += 1
			shop.deliveries[`L{shop.lotSeq}`] = {
				p = line.p,
				b = boxes,
				u = units,
				due = now + tripSeconds * trip,
				cost = cost,
				o = number,
				s = tripSeconds,
				d = vehicleId,
			}
			left -= units
			paid -= cost
			free -= boxes
		end
	end
end

-- Grava o pedido que o jogador vai buscar.
function OrderLogic.placePickup(shop: any, quote: Quote, number: number, products: any)
	local lines = {}
	for _, line in quote.lines do
		table.insert(lines, { p = line.p, u = line.u, g = 0, c = products.get(line.p).unitsPerBox })
	end
	shop.orders = shop.orders or {}
	table.insert(shop.orders, { o = number, l = lines })
end

return OrderLogic
