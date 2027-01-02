--!strict
--[[
	DriveThruLogic: caminho e fila do drive-thru. Módulo PURO.

	plan: acha o trajeto de mão única rua -> totem -> pagamento -> retirada ->
	rua, só no térreo, pela mesma regra de pista das vagas (Parking.open). O
	carro nunca dá ré nem gira no lugar: meia-volta pede uma reta de TURN
	células entre as duas curvas. Sem esse trajeto o drive-thru não abre.

	step: a fila. Cada carro ocupa um lugar do trajeto (slot) e só avança quando
	o da frente está vazio. O pedido é cobrado e os ingredientes baixam no mesmo
	instante, no pagamento (função `charge` do serviço).

	Salvo em profile.shop.drive (chave opcional, sem subir a versão):
	  off   fechado pelo dono
	  n, r  carros atendidos e faturamento
]]

local DriveThruLogic = {}

export type Cell = { x: number, z: number, f: number }
export type Slot = { kind: string, at: number, pid: string? } -- at = ponto do trajeto
export type Plan = {
	missing: string?, -- "menu" | "window" | "entry" | "reach" | "exit" | "close"
	points: { Cell },
	slots: { Slot }, -- do fim da fila para a retirada
}
export type Saved = { off: boolean?, n: number, r: number }
export type Car = {
	id: number,
	slot: number, -- 0 = saindo
	state: string, -- move, idle, serve, done, exit
	t: number,
	order: any?,
	paid: boolean?,
	prep: number,
}
export type Sim = { cars: { Car }, seq: number, acc: number }
export type Event = { kind: string, id: number, from: number?, to: number?, amount: number? }

function DriveThruLogic.new(): Saved
	return { n = 0, r = 0 }
end

function DriveThruLogic.newSim(): Sim
	return { cars = {}, seq = 0, acc = 0 }
end

function DriveThruLogic.isValid(saved: any): boolean
	if saved == nil then
		return true
	end
	local function whole(v: any): boolean
		return type(v) == "number" and v >= 0 and v < 1e15 and math.floor(v) == v
	end
	return type(saved) == "table"
		and whole(saved.n)
		and whole(saved.r)
		and (saved.off == nil or type(saved.off) == "boolean")
end

-- ---------------------------------------------------------------- caminho

-- Frente da peça (+Z do modelo) para cada giro: FRONT[r + 1].
local FRONT = { { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 0 } }
local DIRS = { { 0, 1 }, { 1, 0 }, { 0, -1 }, { -1, 0 } }

-- Alguma peça do drive-thru no terreno?
function DriveThruLogic.has(layout: { [string]: any }, cfg: any): boolean
	for _, e in layout do
		if type(e) == "table" and cfg.STAGES[e.i] then
			return true
		end
	end
	return false
end

-- open(x, z): o carro cabe com o centro nesta célula do térreo (Parking.open).
function DriveThruLogic.plan(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number,
	open: (number, number) -> boolean,
	cfg: any
): Plan
	local out: Plan = { points = {}, slots = {} }
	local span = size + 16
	local function key(x: number, z: number): number
		return (z + 8) * span + x + 8
	end
	-- Onde o carro para em cada etapa: dois blocos à frente da peça, andando
	-- ao longo dela.
	local stops: { [string]: { [number]: { pid: string, alongX: boolean } } } =
		{ order = {}, pay = {}, pickup = {} }
	local count = { order = 0, pay = 0, pickup = 0 }
	local pids = {}
	for pid, e in layout do
		if type(e) == "table" and cfg.STAGES[e.i] and (e.f or 0) == 0 then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	for _, pid in pids do
		local e = layout[pid]
		local stage = cfg.STAGES[e.i]
		local front = FRONT[e.r % 4 + 1]
		count[stage] += 1
		for _, c in build.cells(catalog.get(e.i), e.x, e.z, e.r) do
			local k = key(c[1] + 2 * front[1], c[2] + 2 * front[2])
			stops[stage][k] = stops[stage][k] or { pid = pid, alongX = front[1] == 0 }
		end
	end
	if count.order == 0 then
		out.missing = "menu"
		return out
	elseif count.pickup == 0 then
		out.missing = "window"
		return out
	end

	-- Busca em largura no estado (etapa, célula, direção, última curva, reta).
	local function search(stages: { string }): ({ any }?, number)
		local seen: { [number]: boolean } = {}
		local queue = {}
		local best = 0
		local function push(node: any)
			local stage = node.stage
			local target = stops[stages[stage + 1] or ""]
			local stop = target and target[key(node.x, node.z)]
			if stop and stop.alongX == (DIRS[node.d][1] ~= 0) then
				stage += 1
				node.stage, node.pid = stage, stop.pid
			end
			best = math.max(best, stage)
			local state = ((stage * 4 + node.d - 1) * 3 + node.turn + 1) * (cfg.TURN + 1) + node.run
			local k = state * span * span + key(node.x, node.z)
			if not seen[k] then
				seen[k] = true
				table.insert(queue, node)
			end
		end
		local mid = size // 2
		for _, x in { mid, mid - 1, mid + 1, mid - 2 } do
			if open(x, -2) then
				push({ x = x, z = -2, d = 1, turn = 0, run = cfg.TURN, stage = 0 })
			end
		end
		local i = 1
		while i <= #queue do
			local p = queue[i]
			i += 1
			if p.stage == #stages and p.z == -2 and p.d == 3 then
				local path = {}
				local node = p
				while node do
					table.insert(path, 1, node)
					node = node.prev
				end
				return path, best
			end
			for turn = -1, 1 do
				-- Duas curvas seguidas para o mesmo lado: só com reta no meio.
				if turn == 0 or turn ~= p.turn or p.run >= cfg.TURN then
					local d = (p.d - 1 + turn) % 4 + 1
					local x, z = p.x + DIRS[d][1], p.z + DIRS[d][2]
					if open(x, z) then
						push({
							x = x,
							z = z,
							d = d,
							turn = if turn == 0 then p.turn else turn,
							run = if turn == 0 then math.min(cfg.TURN, p.run + 1) else 1,
							stage = p.stage,
							prev = p,
						})
					end
				end
			end
		end
		return nil, best
	end

	local path, best = nil, 0
	if count.pay > 0 then
		path = search({ "order", "pay", "pickup" })
	end
	if not path then
		-- Sem janela de pagamento no caminho: paga na retirada.
		path, best = search({ "order", "pickup" })
	end
	if not path then
		out.missing = if best == 0 then "entry" elseif best == 1 then "reach" else "exit"
		return out
	end
	local stage = 0
	local marks: { Slot } = {}
	for i, node in path do
		table.insert(out.points, { x = node.x, z = node.z, f = 0 })
		if node.stage > stage then
			stage = node.stage
			local last = marks[#marks]
			if last and i - last.at < cfg.GAP then
				out.missing = "close"
				return out
			end
			table.insert(marks, { kind = cfg.STAGES[layout[node.pid].i], at = i, pid = node.pid })
		end
	end
	-- Fila atrás do totem. Não vale onde passa quem já foi atendido: um carro
	-- parado ali fecharia a saída.
	local order = marks[1].at
	for n = 1, cfg.QUEUE do
		local at = order - n * cfg.GAP
		if at < 4 then
			break
		end
		local crossing = false
		for i = order + 1, #path do
			if math.max(math.abs(path[i].x - path[at].x), math.abs(path[i].z - path[at].z)) < 3 then
				crossing = true
				break
			end
		end
		if crossing then
			break
		end
		table.insert(marks, 1, { kind = "queue", at = at })
	end
	out.slots = marks
	return out
end

-- Segundos de um ponto a outro do trajeto.
function DriveThruLogic.seconds(from: number, to: number, cell: number, cfg: any): number
	return (to - from) * (cell / cfg.SPEED + 0.05)
end

-- ------------------------------------------------------------------- fila

export type Shop = {
	plan: Plan,
	ready: boolean, -- recebe carros novos
	rate: number, -- velocidade do preparo
	demand: number, -- carros por minuto
	cell: number, -- studs por célula
	-- Escolhe o pedido (nil = nada que dê para fazer).
	choose: () -> any?,
	-- Cobra e baixa os ingredientes; devolve o valor, ou nil se acabou.
	charge: (any) -> number?,
}

function DriveThruLogic.step(sim: Sim, saved: Saved, shop: Shop, dt: number, cfg: any): { Event }
	local events: { Event } = {}
	local slots = shop.plan.slots
	if shop.plan.missing then
		-- O caminho sumiu: os carros vão embora sem pagar.
		for _, car in sim.cars do
			table.insert(events, { kind = "gone", id = car.id })
		end
		sim.cars, sim.acc = {}, 0
		return events
	end
	local function pay(car: Car)
		car.paid = true
		local amount = car.order and shop.charge(car.order)
		if amount and amount > 0 then
			saved.n += 1
			saved.r += amount
			car.prep = cfg.PREP_SECONDS / math.max(0.1, shop.rate)
			table.insert(events, { kind = "sale", id = car.id, amount = amount })
		elseif car.order then
			car.order = nil
			table.insert(events, { kind = "missing", id = car.id })
		end
	end
	local taken: { [number]: boolean } = {}
	for _, car in sim.cars do
		taken[car.slot] = true
	end
	-- Do primeiro da fila para trás: quem está na frente libera o lugar antes.
	local stay = {}
	for _, car in sim.cars do
		car.t -= dt
		car.prep = math.max(0, car.prep - dt)
		local slot = slots[car.slot]
		if car.state == "exit" then
			if car.t <= 0 then
				table.insert(events, { kind = "gone", id = car.id })
				continue
			end
		elseif car.t <= 0 then
			if car.state == "move" then
				if slot.kind == "order" then
					car.state, car.t = "serve", cfg.ORDER_SECONDS
				elseif
					car.order
					and (slot.kind == "pay" or (slot.kind == "pickup" and not car.paid))
				then
					car.state, car.t = "serve", cfg.PAY_SECONDS
				else
					car.state = "idle"
				end
			elseif car.state == "serve" then
				if slot.kind == "order" then
					car.order = shop.choose()
					table.insert(
						events,
						{ kind = if car.order then "order" else "missing", id = car.id }
					)
				else
					pay(car)
				end
				car.state = "idle"
			end
			if car.state == "done" then
				car.state, car.slot = "exit", 0
				taken[#slots] = nil
				car.t = DriveThruLogic.seconds(slot.at, #shop.plan.points, shop.cell, cfg) + 2
				table.insert(events, { kind = "exit", id = car.id, from = slot.at })
			elseif car.state == "idle" and car.slot == #slots then
				if car.prep <= 0 then
					if car.order then
						car.state, car.t = "done", cfg.HAND_SECONDS
						table.insert(events, { kind = "hand", id = car.id })
					else
						car.state, car.t = "done", 0
					end
				end
			elseif car.state == "idle" and not taken[car.slot + 1] then
				taken[car.slot] = nil
				car.slot += 1
				taken[car.slot] = true
				local to = slots[car.slot].at
				car.state = "move"
				car.t = DriveThruLogic.seconds(slot.at, to, shop.cell, cfg)
				table.insert(events, { kind = "move", id = car.id, from = slot.at, to = to })
			end
		end
		table.insert(stay, car)
	end
	sim.cars = stay

	if not shop.ready then
		sim.acc = 0
		return events
	end
	sim.acc = math.min(1, sim.acc + shop.demand / 60 * dt)
	-- Lugar livre mais à frente com tudo vazio atrás dele (ninguém ultrapassa).
	local free = nil
	for k = 1, #slots do
		if taken[k] or slots[k].kind == "pay" or slots[k].kind == "pickup" then
			break
		end
		free = k
	end
	if sim.acc >= 1 and free then
		sim.acc -= 1
		sim.seq += 1
		local to = slots[free].at
		table.insert(sim.cars, {
			id = sim.seq,
			slot = free,
			state = "move",
			t = DriveThruLogic.seconds(1, to, shop.cell, cfg) + 4, -- mais a rua
			prep = 0,
		})
		table.insert(events, { kind = "arrive", id = sim.seq, from = 1, to = to })
	end
	return events
end

return DriveThruLogic
