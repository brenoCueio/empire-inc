--!strict
--[[
	MachineLogic: a regra única das máquinas que vendem sozinhas (Config/
	Machines diz o que muda entre elas).

	Módulo PURO: recebe Config.Machines (cfg), Config.Products (products) e um
	gerador rng() -> [0, 1). Testado com Lune.

	Salvo em profile.shop.machines (chave opcional, sem subir a versão):
	  seq   contador das vendas (ids do livro-caixa)
	  list  { [pid] = Machine }
	Só em memória: a simulação dos clientes (Sim). Estoque e dinheiro mudam
	juntos, no instante em que o produto sai; antes disso a unidade fica só
	reservada, então ninguém perde nada se o servidor cair.

	Ciclo: walk -> (line) -> look -> pay -> serve -> take -> sai.
]]

local MachineLogic = {}

export type Slot = { p: string, u: number, f: string? } -- f = produto fixado
export type Day = { d: number, n: number, r: number, c: number }
export type Machine = {
	l: number, -- nível
	s: { Slot },
	off: boolean?, -- desligada pelo dono
	by: number?, -- repositor responsável (1..n)
	ask: boolean?, -- reposição pedida
	paid: number, -- gasto em melhorias (volta ao retirar a máquina)
	n: number, -- unidades vendidas desde a compra
	r: number, -- faturamento
	c: number, -- custo das mercadorias vendidas
	h: { Day }, -- últimos dias com venda
}
export type Saved = { seq: number, list: { [string]: Machine } }

export type Visitor = {
	id: number,
	pid: string,
	state: string,
	t: number,
	waited: number,
	slot: number?,
	p: string?,
	u: number?,
}
export type Sim = {
	visitors: { Visitor },
	seq: number,
	acc: number,
	reserved: { [string]: number },
}
export type Event = {
	kind: string, -- arrive, line, look, pay, serve, sale, leave
	id: number,
	pid: string,
	p: string?,
	u: number?,
	amount: number?,
	cause: string?, -- só em leave sem compra
	n: number?, -- só em sale: número da venda (id no livro-caixa)
}

-- ----------------------------------------------------------------- estoque

-- Espaço k da máquina, no mesmo formato das seções de gôndola ("p12-s2").
function MachineLogic.key(pid: string, k: number): string
	return `{pid}-s{k}`
end

function MachineLogic.split(key: string): (string, number?)
	local pid, k = string.match(key, "^(.+)%-s(%d+)$")
	if pid then
		return pid, tonumber(k)
	end
	return key, nil
end

local function specOf(layout: { [string]: any }, pid: string, cfg: any): any?
	local entry = layout[pid]
	return if type(entry) == "table" then cfg.LIST[entry.i] else nil
end
MachineLogic.specOf = specOf

function MachineLogic.capacity(spec: any, level: number, cfg: any): number
	return math.floor(spec.units * cfg.LEVELS[level].units)
end

-- Segundos de cada atendimento (ou de uso, na ficha) neste nível.
function MachineLogic.seconds(spec: any, level: number, cfg: any): number
	local k = cfg.LEVELS[level].seconds
	return spec.seconds * (if spec.play then math.max(cfg.PLAY_FASTEST, k) else k)
end

function MachineLogic.new(spec: any): Machine
	local slots = {}
	for k = 1, spec.slots do
		slots[k] = { p = "", u = 0 }
	end
	return { l = 1, s = slots, paid = 0, n = 0, r = 0, c = 0, h = {} }
end

-- Devolve unidades ao depósito: caixas inteiras e o resto como caixa aberta.
local function giveBack(shop: any, product: any, units: number)
	shop.partial = shop.partial or {}
	local total = units + (shop.partial[product.id] or 0)
	local boxes = total // product.unitsPerBox
	local rest = total - boxes * product.unitsPerBox
	if boxes > 0 then
		shop.stock[product.id] = (shop.stock[product.id] or 0) + boxes
	end
	shop.partial[product.id] = if rest > 0 then rest else nil
end

-- Cria o registro das máquinas novas da planta (inclusive as que eram
-- decoração) e fecha o das retiradas: mercadoria volta ao depósito e o valor
-- das melhorias volta ao dono. Devolve { pid, refund, n } das retiradas (n: número
-- único; a mesma peça pode voltar com "desfazer" e ser retirada outra vez).
function MachineLogic.reconcile(
	shop: any,
	layout: { [string]: any },
	products: any,
	cfg: any
): { { pid: string, refund: number, n: number } }
	local gone = {}
	local saved: Saved? = shop.machines
	for pid, entry in layout do
		local spec = type(entry) == "table" and cfg.LIST[entry.i]
		if spec and not (saved and saved.list[pid]) then
			local s: Saved = saved or { seq = 0, list = {} }
			saved = s
			shop.machines = s
			s.list[pid] = MachineLogic.new(spec)
		elseif spec and saved then
			-- A tabela ganhou espaços depois da compra.
			local slots = saved.list[pid].s
			while #slots < spec.slots do
				table.insert(slots, { p = "", u = 0 })
			end
		end
	end
	if saved then
		for pid, m in saved.list do
			if not specOf(layout, pid, cfg) then
				for _, slot in m.s do
					local product = products.get(slot.p)
					if product and slot.u > 0 then
						giveBack(shop, product, slot.u)
					end
				end
				saved.list[pid] = nil
				saved.seq += 1
				table.insert(gone, { pid = pid, refund = m.paid, n = saved.seq })
			end
		end
	end
	return gone
end

local function find(shop: any, pid: string): Machine?
	return shop.machines and shop.machines.list[pid]
end
MachineLogic.find = find

-- Fixa o produto de um espaço (nil = livre). O que já está dentro é vendido
-- até acabar; só depois entra o escolhido.
function MachineLogic.setProduct(
	shop: any,
	layout: { [string]: any },
	pid: string,
	k: number,
	productId: string?,
	products: any,
	cfg: any
): (boolean, string?)
	local m, spec = find(shop, pid), specOf(layout, pid, cfg)
	local slot = m and m.s[k]
	if not spec or not slot then
		return false, "not_machine"
	end
	if productId and not cfg.accepts(layout[pid].i, products.get(productId)) then
		return false, "wrong_product"
	end
	slot.f = productId
	return true, nil
end

-- Espaço que pode receber o produto: o que já o tem, depois o fixado nele,
-- depois um livre e vazio.
local function slotFor(m: Machine, productId: string, cap: number): (number?, string?)
	local fixed, free, full, other = nil, nil, false, false
	for k, slot in m.s do
		if slot.u > 0 then
			if slot.p == productId and (slot.f == nil or slot.f == productId) then
				if slot.u < cap then
					return k, nil
				end
				full = true
			end
		elseif slot.f == productId then
			fixed = fixed or k
		elseif slot.f == nil then
			free = free or k
		else
			other = true
		end
	end
	local k = fixed or free
	if k then
		return k, nil
	end
	return nil, if full then "full" elseif other then "assigned_other" else "other_product"
end

-- Abastece com a caixa da mão. Devolve ok, erro e unidades postas.
function MachineLogic.fillFromHand(
	shop: any,
	layout: { [string]: any },
	pid: string,
	products: any,
	cfg: any
): (boolean, string?, number)
	local m, spec = find(shop, pid), specOf(layout, pid, cfg)
	if not m or not spec then
		return false, "not_machine", 0
	end
	local hand = shop.hand
	if not hand then
		return false, "no_stock", 0
	end
	if not cfg.accepts(layout[pid].i, products.get(hand.p)) then
		return false, "wrong_product", 0
	end
	local cap = MachineLogic.capacity(spec, m.l, cfg)
	local total = 0
	-- Uma caixa pode encher mais de um espaço do mesmo produto.
	while hand.u > 0 do
		local k, err = slotFor(m, hand.p, cap)
		if not k then
			if total == 0 then
				return false, err, 0
			end
			break
		end
		local slot = m.s[k]
		local put = math.min(hand.u, cap - slot.u)
		slot.p = hand.p
		slot.u += put
		hand.u -= put
		total += put
		if slot.f == nil then
			-- Livre: não espalha o mesmo produto por todos os espaços.
			break
		end
	end
	if hand.u <= 0 then
		shop.hand = nil
	end
	m.ask = nil
	return true, nil, total
end

local function inDepot(shop: any, id: string, products: any): number
	local product = products.get(id)
	return (shop.stock[id] or 0) * (if product then product.unitsPerBox else 0)
		+ (shop.partial and shop.partial[id] or 0)
end

-- Próxima reposição de um repositor: máquina com pedido do dono primeiro,
-- depois o espaço mais vazio (até a metade). Não mexe em nada. `busy` são
-- destinos de outros funcionários; `worker`/`workers` respeitam o responsável.
function MachineLogic.restockPlan(
	shop: any,
	layout: { [string]: any },
	products: any,
	cfg: any,
	busy: { [string]: boolean }?,
	worker: number?,
	workers: number?,
	blocked: { [string]: boolean }?
): (string?, string?, number, boolean)
	local saved: Saved? = shop.machines
	local bestKey, bestProduct, bestScore, bestFill, bestAsk = nil, nil, math.huge, math.huge, false
	if not saved then
		return nil, nil, math.huge, false
	end
	local pids = {}
	for pid in saved.list do
		table.insert(pids, pid)
	end
	table.sort(pids)
	for _, pid in pids do
		local m = saved.list[pid]
		local spec = specOf(layout, pid, cfg)
		local mine = worker == nil or m.by == nil or m.by == worker or m.by > (workers or math.huge)
		if spec and mine and not (blocked and blocked[pid]) then
			local cap = MachineLogic.capacity(spec, m.l, cfg)
			local inside = {}
			for _, slot in m.s do
				if slot.u > 0 then
					inside[slot.p] = true
				elseif slot.f then
					inside[slot.f] = true
				end
			end
			for k, slot in m.s do
				local key = MachineLogic.key(pid, k)
				local id: string? = nil
				if slot.u > 0 then
					if slot.f == nil or slot.f == slot.p then
						id = slot.p
					end
				elseif slot.f then
					id = slot.f
				else
					-- Livre: o compatível com mais unidades que ainda não está dentro.
					local most = 0
					local function try(other: string)
						local have = inDepot(shop, other, products)
						if
							not inside[other]
							and (have > most or (have == most and id and other < id))
							and cfg.accepts(layout[pid].i, products.get(other))
						then
							id, most = other, have
						end
					end
					for other in shop.stock do
						try(other)
					end
					for other in shop.partial or {} do
						try(other)
					end
				end
				local fill = slot.u / cap
				local enough = if m.ask then slot.u < cap else fill <= 0.5
				if
					id
					and enough
					and not (busy and busy[key])
					and inDepot(shop, id, products) > 0
				then
					local score = fill - (if m.ask then 10 else 0)
					if score < bestScore then
						bestKey, bestProduct, bestScore = key, id, score
						bestFill, bestAsk = fill, m.ask == true
					end
				end
			end
		end
	end
	return bestKey, bestProduct, bestFill, bestAsk
end

-- O repositor chegou: tira uma caixa do depósito (a aberta primeiro), enche o
-- espaço e devolve a sobra. Confere tudo de novo.
function MachineLogic.restockApply(
	shop: any,
	layout: { [string]: any },
	products: any,
	cfg: any,
	key: string,
	productId: string
): boolean
	local pid, k = MachineLogic.split(key)
	local m, spec = find(shop, pid), specOf(layout, pid, cfg)
	local slot = m and k and m.s[k]
	local product = products.get(productId)
	if not m or not spec or not slot or not cfg.accepts(layout[pid].i, product) then
		return false
	end
	if (slot.u > 0 and slot.p ~= productId) or (slot.f and slot.f ~= productId) then
		return false
	end
	local room = MachineLogic.capacity(spec, m.l, cfg) - slot.u
	if room <= 0 then
		return false
	end
	shop.partial = shop.partial or {}
	local units = shop.partial[productId] or 0
	if units > 0 then
		shop.partial[productId] = nil
	elseif (shop.stock[productId] or 0) > 0 then
		shop.stock[productId] -= 1
		if shop.stock[productId] <= 0 then
			shop.stock[productId] = nil
		end
		units = product.unitsPerBox
	else
		return false
	end
	local put = math.min(units, room)
	slot.p = productId
	slot.u += put
	if units > put then
		giveBack(shop, product, units - put)
	end
	-- Pedido atendido quando não há mais nada para levar.
	if m.ask then
		local rest = MachineLogic.restockPlan(shop, { [pid] = layout[pid] }, products, cfg)
		if not rest then
			m.ask = nil
		end
	end
	return true
end

-- Pede reposição. Falha se não há no depósito nada que caiba.
function MachineLogic.ask(
	shop: any,
	layout: { [string]: any },
	pid: string,
	products: any,
	cfg: any
): boolean
	local m = find(shop, pid)
	if not m or not specOf(layout, pid, cfg) then
		return false
	end
	m.ask = true
	if not MachineLogic.restockPlan(shop, { [pid] = layout[pid] }, products, cfg) then
		m.ask = nil
		return false
	end
	return true
end

-- ----------------------------------------------------------------- melhorias

-- Preço do próximo nível (nil = já está no máximo).
function MachineLogic.upgradeCost(m: Machine, price: number, cfg: any): number?
	local next = cfg.LEVELS[m.l + 1]
	return if next then math.floor(price * next.cost + 0.5) else nil
end

-- Sobe um nível depois de pago (o serviço cobra antes).
function MachineLogic.upgrade(m: Machine, cost: number)
	m.l += 1
	m.paid += cost
end

-- ----------------------------------------------------------------- clientes

function MachineLogic.newSim(): Sim
	return { visitors = {}, seq = 0, acc = 0, reserved = {} }
end

local function free(sim: Sim, pid: string, k: number, slot: Slot): number
	return slot.u - (sim.reserved[MachineLogic.key(pid, k)] or 0)
end

-- "on" vende; "off" desligada; "blocked" sem acesso; "empty" sem mercadoria.
function MachineLogic.status(m: Machine, blocked: boolean?, spec: any?): string
	if m.off then
		return "off"
	elseif blocked then
		return "blocked"
	elseif spec and spec.play then
		return "on" -- uso pago não tem mercadoria para acabar
	end
	for _, slot in m.s do
		if slot.u > 0 then
			return "on"
		end
	end
	return "empty"
end

-- Clientes por minuto de cada máquina funcionando. Iguais dividem a procura
-- e o excesso do terreno rende menos.
function MachineLogic.demand(
	shop: any,
	layout: { [string]: any },
	cfg: any,
	boost: number?,
	blocked: { [string]: boolean }?
): ({ [string]: number }, number)
	local byKind: { [string]: { { pid: string, pull: number } } } = {}
	for pid, m in if shop.machines then shop.machines.list else {} do
		local spec = specOf(layout, pid, cfg)
		if spec and MachineLogic.status(m, blocked and blocked[pid], spec) == "on" then
			byKind[spec.kind] = byKind[spec.kind] or {}
			table.insert(
				byKind[spec.kind],
				{ pid = pid, pull = spec.pull * cfg.LEVELS[m.l].pull * (boost or 1) }
			)
		end
	end
	local out, total = {}, 0
	for _, list in byKind do
		table.sort(list, function(a, b)
			if a.pull ~= b.pull then
				return a.pull > b.pull
			end
			return a.pid < b.pid
		end)
		for rank, e in list do
			out[e.pid] = e.pull * cfg.SAME_KIND ^ (rank - 1)
			total += out[e.pid]
		end
	end
	if total > cfg.FULL_PER_MIN then
		local kept = cfg.FULL_PER_MIN + (total - cfg.FULL_PER_MIN) * cfg.OVER
		for pid in out do
			out[pid] *= kept / total
		end
		total = kept
	end
	return out, total
end

-- Registra a venda no total e no dia. day = dia corrido (UTC).
function MachineLogic.record(
	m: Machine,
	units: number,
	amount: number,
	cost: number,
	day: number,
	cfg: any
)
	m.n += units
	m.r += amount
	m.c += cost
	local last = m.h[#m.h]
	if not last or last.d ~= day then
		last = { d = day, n = 0, r = 0, c = 0 }
		table.insert(m.h, last)
		while #m.h > cfg.HISTORY_DAYS do
			table.remove(m.h, 1)
		end
	end
	last.n += units
	last.r += amount
	last.c += cost
end

-- O boneco chegou à máquina (ou não há boneco): começa o atendimento.
-- ok = false: não achou caminho e vai embora.
function MachineLogic.arrived(sim: Sim, id: number, ok: boolean)
	for _, v in sim.visitors do
		if v.id == id and v.state == "walk" then
			v.state = if ok then "line" else "lost"
		end
	end
end

-- Um passo da simulação. O serviço transforma os eventos em bonecos, sons e
-- lançamentos no livro-caixa.
function MachineLogic.step(
	sim: Sim,
	shop: any,
	layout: { [string]: any },
	dt: number,
	rng: () -> number,
	products: any,
	cfg: any,
	day: number,
	boost: number?,
	blocked: { [string]: boolean }?
): { Event }
	local events: { Event } = {}
	local rates, total = MachineLogic.demand(shop, layout, cfg, boost, blocked)

	-- Chegadas: sorteia a máquina pela procura de cada uma.
	sim.acc = math.min(2, sim.acc + total / 60 * dt)
	if total <= 0 then
		sim.acc = 0
	end
	while sim.acc >= 1 and #sim.visitors < cfg.MAX_VISITORS do
		sim.acc -= 1
		local pids = {}
		for pid in rates do
			table.insert(pids, pid)
		end
		table.sort(pids)
		local pick = rng() * total
		local chosen = pids[#pids]
		for _, pid in pids do
			pick -= rates[pid]
			if pick < 0 then
				chosen = pid
				break
			end
		end
		local line = 0
		for _, v in sim.visitors do
			if v.pid == chosen then
				line += 1
			end
		end
		-- Fila cheia: o cliente nem entra.
		local play = (specOf(layout, chosen, cfg) :: any).play
		if line < cfg.LINE + (if play then play.seats else 1) then
			sim.seq += 1
			table.insert(
				sim.visitors,
				{ id = sim.seq, pid = chosen, state = "walk", t = 0, waited = 0 }
			)
			table.insert(events, { kind = "arrive", id = sim.seq, pid = chosen })
		end
	end

	local busy: { [string]: number } = {}
	for _, v in sim.visitors do
		if v.state == "look" or v.state == "pay" or v.state == "serve" or v.state == "take" then
			busy[v.pid] = (busy[v.pid] or 0) + 1
		end
	end

	local stay = {}
	for _, v in sim.visitors do
		local m, spec = find(shop, v.pid), specOf(layout, v.pid, cfg)
		local key = if v.slot then MachineLogic.key(v.pid, v.slot) else nil
		local cause: string? = nil
		local done = false
		v.t -= dt
		if v.state == "take" then
			done = v.t <= 0 or not m
		elseif v.state == "lost" then
			cause = "blocked"
		elseif not m or not spec then
			cause = "gone"
		elseif m.off or (blocked and blocked[v.pid]) then
			cause = "off"
		elseif v.state == "line" then
			if (busy[v.pid] or 0) < (if spec.play then spec.play.seats else 1) then
				busy[v.pid] = (busy[v.pid] or 0) + 1
				v.state, v.t = "look", cfg.LOOK_SECONDS
				table.insert(events, { kind = "look", id = v.id, pid = v.pid })
			else
				v.waited += dt
				if v.waited > cfg.PATIENCE then
					cause = "slowQueue"
				end
			end
		elseif v.state == "look" and v.t <= 0 and spec.play then
			v.state, v.t = "pay", cfg.PAY_SECONDS
			table.insert(events, { kind = "pay", id = v.id, pid = v.pid })
		elseif v.state == "pay" and v.t <= 0 and spec.play then
			-- A ficha é cobrada ao entrar; o tempo de uso vem depois.
			MachineLogic.record(m, 1, spec.play.price, 0, day, cfg)
			shop.machines.seq += 1
			v.state, v.t = "take", MachineLogic.seconds(spec, m.l, cfg)
			table.insert(events, {
				kind = "sale",
				id = v.id,
				pid = v.pid,
				u = 1,
				amount = spec.play.price,
				n = shop.machines.seq,
			})
			table.insert(events, { kind = "serve", id = v.id, pid = v.pid })
		elseif v.state == "look" and v.t <= 0 then
			local options = {}
			for k, slot in m.s do
				if free(sim, v.pid, k, slot) > 0 then
					table.insert(options, k)
				end
			end
			if #options == 0 then
				cause = "missing"
			else
				local k = options[1 + math.floor(rng() * #options) % #options]
				local slot = m.s[k]
				local want = if rng() < cfg.SECOND_UNIT then 2 else 1
				v.slot, v.p = k, slot.p
				v.u = math.min(want, free(sim, v.pid, k, slot))
				key = MachineLogic.key(v.pid, k)
				sim.reserved[key :: string] = (sim.reserved[key :: string] or 0) + v.u :: number
				v.state, v.t = "pay", cfg.PAY_SECONDS
				table.insert(events, { kind = "pay", id = v.id, pid = v.pid, p = v.p, u = v.u })
			end
		elseif v.state == "pay" and v.t <= 0 then
			v.state, v.t = "serve", MachineLogic.seconds(spec, m.l, cfg)
			table.insert(events, { kind = "serve", id = v.id, pid = v.pid, p = v.p, u = v.u })
		elseif v.state == "serve" and v.t <= 0 then
			local slot = m.s[v.slot :: number]
			local product = products.get(v.p)
			local units = if slot and slot.p == v.p then math.min(v.u :: number, slot.u) else 0
			if units <= 0 or not product then
				cause = "missing"
			else
				slot.u -= units
				local amount = units * product.refPrice
				local cost = math.floor(units * product.boxCost / product.unitsPerBox + 0.5)
				MachineLogic.record(m, units, amount, cost, day, cfg)
				shop.machines.seq += 1
				v.state, v.t = "take", cfg.TAKE_SECONDS
				table.insert(events, {
					kind = "sale",
					id = v.id,
					pid = v.pid,
					p = v.p,
					u = units,
					amount = amount,
					n = shop.machines.seq,
				})
			end
		end
		-- A reserva acaba quando o produto sai ou o cliente desiste.
		if key and (cause or v.state == "take") and v.u then
			local left = (sim.reserved[key] or 0) - v.u
			sim.reserved[key] = if left > 0 then left else nil
			v.u = nil
		end
		if done or cause then
			table.insert(events, { kind = "leave", id = v.id, pid = v.pid, cause = cause })
		else
			table.insert(stay, v)
		end
	end
	sim.visitors = stay
	return events
end

-- ----------------------------------------------------------------- perfil

local function whole(v: any, min: number): boolean
	return type(v) == "number" and v >= min and v < 1e15 and math.floor(v) == v
end

function MachineLogic.isValid(saved: any): boolean
	if saved == nil then
		return true
	end
	if type(saved) ~= "table" or not whole(saved.seq, 0) or type(saved.list) ~= "table" then
		return false
	end
	for pid, m in saved.list do
		if type(pid) ~= "string" or type(m) ~= "table" then
			return false
		end
		if not (whole(m.l, 1) and m.l <= 5 and whole(m.paid, 0) and whole(m.n, 0)) then
			return false
		end
		if not (whole(m.r, 0) and whole(m.c, 0) and (m.by == nil or whole(m.by, 1))) then
			return false
		end
		if type(m.s) ~= "table" or type(m.h) ~= "table" then
			return false
		end
		for _, slot in m.s do
			if
				type(slot) ~= "table"
				or type(slot.p) ~= "string"
				or not whole(slot.u, 0)
				or (slot.f ~= nil and type(slot.f) ~= "string")
			then
				return false
			end
		end
		for _, day in m.h do
			if type(day) ~= "table" or not (whole(day.d, 0) and whole(day.n, 0)) then
				return false
			end
			if not (whole(day.r, 0) and whole(day.c, 0)) then
				return false
			end
		end
	end
	return true
end

return MachineLogic
