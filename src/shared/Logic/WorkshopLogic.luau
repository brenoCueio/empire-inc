--!strict
--[[
	WorkshopLogic: oficina, autopeças e estética automotiva (capítulo 8).

	Ordem de serviço: orçamento tabelado -> aceite -> peças separadas do
	depósito -> box -> pronto -> pagamento. As peças saem do depósito no
	aceite e ficam presas à ordem (held), salvas no perfil: nada some se o
	servidor cair e nada aparece duas vezes. Cancelar antes de concluir
	devolve as peças e não cobra nada.

	Sem a peça no aceite, a ordem espera ("waiting") sem ocupar box; o box
	fica livre para outro serviço que tenha peça. Quando a peça chega, a
	ordem volta à fila.

	As peças são produtos comuns (podem ser vendidas avulsas na prateleira).
	Unidades no depósito = caixas fechadas × unidades + caixa aberta (partial).
]]

local WorkshopLogic = {}

export type Service = {
	id: string,
	parts: { [string]: number }, -- produto -> unidades
	price: number, -- tabela (peças + mão de obra)
	seconds: number, -- tempo no box
}

WorkshopLogic.SERVICES = table.freeze({
	{
		id = "oil_change",
		parts = { part_oil = 1, part_oil_filter = 1 },
		price = 180,
		seconds = 30,
	},
	{ id = "brakes", parts = { part_brake_pads = 1 }, price = 260, seconds = 40 },
	{ id = "tires", parts = { part_tire = 4 }, price = 1_500, seconds = 60 },
	{ id = "battery", parts = { part_battery = 1 }, price = 520, seconds = 25 },
	{ id = "wipers", parts = { part_wiper = 2 }, price = 90, seconds = 15 },
	{ id = "wash", parts = {}, price = 60, seconds = 20 },
} :: { Service })

export type Order = {
	s: string, -- serviço
	status: "waiting" | "queued" | "bay",
	held: { [string]: number }, -- peças presas à ordem
	bay: string?,
	t: number, -- segundos restantes no box
}
export type Workshop = {
	orders: { [string]: Order },
	seq: number,
	done: number,
}

function WorkshopLogic.new(): Workshop
	return { orders = {}, seq = 0, done = 0 }
end

-- Peças que as ordens em espera ainda precisam (produto -> unidades). O
-- estoquista leva estas caixas primeiro.
function WorkshopLogic.neededParts(w: Workshop?): { [string]: number }
	local out: { [string]: number } = {}
	if not w then
		return out
	end
	for _, o in w.orders do
		local svc = o.status == "waiting" and WorkshopLogic.service(o.s)
		if svc then
			for id, n in svc.parts do
				out[id] = (out[id] or 0) + n
			end
		end
	end
	return out
end

-- Peças que ficam no depósito enquanto houver oficina: as das ordens
-- abertas e todas as que algum serviço usa (o repositor não as leva para
-- o expositor de venda antes de a ordem chegar; QA bloco 6, item 3).
function WorkshopLogic.reservedParts(w: Workshop?): { [string]: number }
	local out = WorkshopLogic.neededParts(w)
	if w then
		for _, svc in WorkshopLogic.SERVICES do
			for id in svc.parts do
				out[id] = math.max(out[id] or 0, 1)
			end
		end
	end
	return out
end

function WorkshopLogic.service(id: string): Service?
	for _, s in WorkshopLogic.SERVICES do
		if s.id == id then
			return s
		end
	end
	return nil
end

-- Unidades soltas de um produto no depósito.
function WorkshopLogic.unitsInStock(shop: any, productId: string, products: any): number
	local p = products.get(productId)
	if not p then
		return 0
	end
	local partial = shop.partial or {}
	return (shop.stock[productId] or 0) * p.unitsPerBox + (partial[productId] or 0)
end

-- Tira n unidades do depósito (caixa aberta primeiro). Atômico: confere antes.
local function takeUnits(shop: any, productId: string, n: number, products: any): boolean
	if WorkshopLogic.unitsInStock(shop, productId, products) < n then
		return false
	end
	local p = products.get(productId)
	shop.partial = shop.partial or {}
	local partial = shop.partial
	while n > 0 do
		local open = partial[productId] or 0
		if open <= 0 then
			shop.stock[productId] -= 1
			if shop.stock[productId] <= 0 then
				shop.stock[productId] = nil
			end
			open = p.unitsPerBox
		end
		local used = math.min(open, n)
		open -= used
		n -= used
		partial[productId] = if open > 0 then open else nil
	end
	return true
end

-- Devolve unidades ao depósito (fecha caixas inteiras de novo).
local function returnUnits(shop: any, productId: string, n: number, products: any)
	local p = products.get(productId)
	if not p or n <= 0 then
		return
	end
	shop.partial = shop.partial or {}
	local partial = shop.partial
	local total = (partial[productId] or 0) + n
	local boxes = total // p.unitsPerBox
	if boxes > 0 then
		shop.stock[productId] = (shop.stock[productId] or 0) + boxes
	end
	local rest = total - boxes * p.unitsPerBox
	partial[productId] = if rest > 0 then rest else nil
end

-- Separa as peças de uma ordem (tudo ou nada). Ordem fixa de produtos.
local function hold(o: Order, shop: any, products: any): boolean
	local svc = WorkshopLogic.service(o.s) :: Service
	local ids = {}
	for id in svc.parts do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		if WorkshopLogic.unitsInStock(shop, id, products) < svc.parts[id] then
			return false
		end
	end
	for _, id in ids do
		takeUnits(shop, id, svc.parts[id], products)
		o.held[id] = svc.parts[id]
	end
	return true
end

-- Cliente aceitou o orçamento: abre a ordem e tenta separar as peças.
-- Devolve o id da ordem (ou nil para serviço desconhecido).
function WorkshopLogic.accept(w: Workshop, shop: any, serviceId: string, products: any): string?
	local svc = WorkshopLogic.service(serviceId)
	if not svc then
		return nil
	end
	w.seq += 1
	local id = `o{w.seq}`
	local o: Order = { s = serviceId, status = "waiting", held = {}, t = svc.seconds }
	if hold(o, shop, products) then
		o.status = "queued"
	end
	w.orders[id] = o
	return id
end

-- Cancelamento antes de concluir: peças voltam, nada é cobrado.
function WorkshopLogic.cancel(w: Workshop, shop: any, id: string, products: any): boolean
	local o = w.orders[id]
	if not o then
		return false
	end
	for pid, n in o.held do
		returnUnits(shop, pid, n, products)
	end
	w.orders[id] = nil
	return true
end

local function sortedIds(w: Workshop): { string }
	local ids = {}
	for id in w.orders do
		table.insert(ids, id)
	end
	-- o2 antes de o10: compara pelo número.
	table.sort(ids, function(a, b)
		return (tonumber(string.sub(a, 2)) or 0) < (tonumber(string.sub(b, 2)) or 0)
	end)
	return ids
end

-- Um passo: ordens à espera tentam separar peças; boxes livres chamam a
-- próxima ordem com peças; trabalho no box avança. Devolve as ordens
-- concluídas ({ id, service, price }) — já fora de w.orders (paga uma vez).
function WorkshopLogic.step(
	w: Workshop,
	shop: any,
	bays: { string },
	dt: number,
	products: any,
	speed: { [string]: number }?, -- box -> multiplicador (mecânico)
	off: { [string]: boolean }? -- boxes sem acesso: terminam o carro, não chamam outro
): { { id: string, service: string, price: number, seq: number } }
	local done = {}
	local busy: { [string]: boolean } = {}
	local valid: { [string]: boolean } = {}
	for _, b in bays do
		valid[b] = true
	end
	for _, id in sortedIds(w) do
		local o = w.orders[id]
		if o.status == "bay" then
			if not (o.bay and valid[o.bay]) then
				-- Box removido no meio: volta para a fila sem perder peças.
				o.status, o.bay = "queued", nil
			else
				busy[o.bay :: string] = true
			end
		end
	end
	for _, id in sortedIds(w) do
		local o = w.orders[id]
		if o.status == "waiting" and hold(o, shop, products) then
			o.status = "queued"
		end
	end
	for _, id in sortedIds(w) do
		local o = w.orders[id]
		if o.status == "queued" then
			for _, b in bays do
				if not busy[b] and not (off and off[b]) then
					busy[b] = true
					o.status, o.bay = "bay", b
					break
				end
			end
		end
	end
	for _, id in sortedIds(w) do
		local o = w.orders[id]
		if o.status == "bay" then
			o.t -= dt * (if speed and o.bay then speed[o.bay] or 1 else 1)
			if o.t <= 0 then
				local svc = WorkshopLogic.service(o.s) :: Service
				w.orders[id] = nil
				w.done += 1
				table.insert(
					done,
					{ id = id, service = o.s, price = svc.price, seq = w.done, bay = o.bay }
				)
			end
		end
	end
	return done
end

-- Box ocupado por qual ordem (para o modelo mostrar o carro no elevador).
function WorkshopLogic.bayOrder(w: Workshop, bay: string): Order?
	for _, o in w.orders do
		if o.status == "bay" and o.bay == bay then
			return o
		end
	end
	return nil
end

function WorkshopLogic.isValid(w: any): boolean
	if type(w) ~= "table" or type(w.orders) ~= "table" then
		return false
	end
	if type(w.seq) ~= "number" or type(w.done) ~= "number" then
		return false
	end
	for id, o in w.orders do
		if type(id) ~= "string" or type(o) ~= "table" or not WorkshopLogic.service(o.s) then
			return false
		end
		if o.status ~= "waiting" and o.status ~= "queued" and o.status ~= "bay" then
			return false
		end
		if type(o.held) ~= "table" or type(o.t) ~= "number" then
			return false
		end
		for k, n in o.held do
			if type(k) ~= "string" or type(n) ~= "number" or n < 0 or n % 1 ~= 0 then
				return false
			end
		end
	end
	return true
end

return WorkshopLogic
