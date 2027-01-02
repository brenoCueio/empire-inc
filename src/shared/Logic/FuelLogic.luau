--!strict
--[[
	FuelLogic: regras do posto de combustível. Módulo PURO (recebe Config.Fuel).

	Salvo em profile.shop.fuel (chave opcional, sem subir a versão):
	  l    litros no tanque
	  due  pedidos a caminho { at = hora da chegada, l = litros }
	  n, r, c  carros atendidos, faturamento e custo do combustível vendido
	Só em memória: os carros (Sim). O litro sai do tanque e o dinheiro entra no
	mesmo instante, no fim do pagamento; antes disso fica só reservado.

	Ciclo do carro: drive -> fill -> pay -> out -> some.
]]

local FuelLogic = {}

export type Order = { at: number, l: number }
export type Saved = { l: number, due: { Order }, n: number, r: number, c: number }
export type Car = {
	id: number,
	bay: string,
	state: string,
	t: number,
	drive: number, -- segundos da rua até a bomba
	want: number,
	l: number, -- reservado (0 = ainda nada)
}
export type Sim = { cars: { Car }, seq: number, acc: number }
export type Survey = {
	bays: { [string]: string }, -- baia em uso -> bomba dela
	total: number, -- baias construídas
	capacity: number,
	missing: string?, -- "bay" | "pump" | "tank" | "access"; nil = pode vender
}
export type Event = {
	kind: string, -- arrive, fill, pay, sale, leave, gone
	id: number,
	bay: string,
	l: number?,
	seconds: number?,
	amount: number?,
}

function FuelLogic.new(): Saved
	return { l = 0, due = {}, n = 0, r = 0, c = 0 }
end

function FuelLogic.newSim(): Sim
	return { cars = {}, seq = 0, acc = 0 }
end

local function whole(v: any, min: number): boolean
	return type(v) == "number" and v >= min and v < 1e15 and math.floor(v) == v
end

function FuelLogic.isValid(saved: any): boolean
	if saved == nil then
		return true
	end
	if type(saved) ~= "table" or type(saved.due) ~= "table" then
		return false
	end
	if
		not (whole(saved.l, 0) and whole(saved.n, 0) and whole(saved.r, 0) and whole(saved.c, 0))
	then
		return false
	end
	for _, o in saved.due do
		if type(o) ~= "table" or not whole(o.at, 0) or not whole(o.l, 1) then
			return false
		end
	end
	return true
end

-- Cada baia usa uma bomba encostada nela (dos lados ou no fundo), e cada bomba
-- atende uma baia. off: baias que carro nenhum alcança ({ [pid] = true }).
function FuelLogic.survey(
	layout: { [string]: any },
	catalog: any,
	build: any,
	bays: { [string]: any },
	areas: (any, number, number, number) -> (any, any),
	cfg: any,
	off: { [string]: boolean }?
): Survey
	local out: Survey = { bays = {}, total = 0, capacity = 0 }
	local list, pumps = {}, {}
	for pid, e in layout do
		if type(e) ~= "table" then
			continue
		end
		if bays[e.i] then
			table.insert(list, pid)
		elseif cfg.PUMPS[e.i] then
			table.insert(pumps, pid)
		end
		out.capacity += cfg.TANKS[e.i] or 0
	end
	table.sort(list)
	table.sort(pumps)
	out.total = #list
	local taken = {}
	local blocked = false
	for _, pid in list do
		if off and off[pid] then
			blocked = true
			continue
		end
		local e = layout[pid]
		local spot, lane = areas(catalog.get(e.i), e.x, e.z, e.r)
		for _, pump in pumps do
			local p = layout[pump]
			if taken[pump] or (p.f or 0) ~= (e.f or 0) then
				continue
			end
			local touches = false
			for _, c in build.cells(catalog.get(p.i), p.x, p.z, p.r) do
				local x, z = c[1], c[2]
				local inX = x >= spot.x0 and x <= spot.x1
				local inZ = z >= spot.z0 and z <= spot.z1
				local near = (inX and (z == spot.z0 - 1 or z == spot.z1 + 1))
					or (inZ and (x == spot.x0 - 1 or x == spot.x1 + 1))
				local front = x >= lane.x0 and x <= lane.x1 and z >= lane.z0 and z <= lane.z1
				touches = touches or (near and not front)
			end
			if touches then
				taken[pump] = true
				out.bays[pid] = pump
				break
			end
		end
	end
	out.missing = if #list == 0
		then "bay"
		elseif #pumps == 0 then "pump"
		elseif out.capacity == 0 then "tank"
		elseif next(out.bays) == nil then (if blocked then "access" else "pump")
		else nil
	return out
end

-- Litros que ainda não estão prometidos a um carro na bomba.
function FuelLogic.free(saved: Saved, sim: Sim): number
	local free = saved.l
	for _, car in sim.cars do
		if car.state == "fill" or car.state == "pay" then
			free -= car.l
		end
	end
	return math.max(0, free)
end

-- ------------------------------------------------------------- fornecedor

function FuelLogic.cost(liters: number, cfg: any): number
	return math.floor(liters * cfg.COST + 0.5)
end

function FuelLogic.onTheWay(saved: Saved): number
	local sum = 0
	for _, o in saved.due do
		sum += o.l
	end
	return sum
end

-- Pode pedir? Devolve o motivo da recusa (nil = pode). O dinheiro é conferido
-- por quem cobra.
function FuelLogic.refuse(saved: Saved?, liters: number, capacity: number, cfg: any): string?
	if not table.find(cfg.ORDERS, liters) then
		return "size"
	elseif capacity <= 0 then
		return "tank"
	elseif saved then
		if #saved.due >= cfg.MAX_ORDERS then
			return "busy"
		elseif saved.l + FuelLogic.onTheWay(saved) + liters > capacity then
			return "full"
		end
	elseif liters > capacity then
		return "full"
	end
	return nil
end

function FuelLogic.order(saved: Saved, liters: number, now: number, cfg: any)
	table.insert(saved.due, { at = now + cfg.DELIVERY_SECONDS, l = liters })
end

-- Descarrega os pedidos vencidos. Devolve os litros que entraram. Se o tanque
-- foi vendido no meio do caminho, nada se perde: fica guardado para o próximo.
function FuelLogic.deliver(saved: Saved, now: number): number
	local sum = 0
	for i = #saved.due, 1, -1 do
		if saved.due[i].at <= now then
			sum += saved.due[i].l
			table.remove(saved.due, i)
		end
	end
	saved.l += sum
	return sum
end

-- ----------------------------------------------------------------- carros

-- Carros por minuto do posto inteiro.
function FuelLogic.demand(bays: number, cfg: any, boost: number?): number
	local sum = 0
	for n = 1, bays do
		sum += cfg.PULL * cfg.SAME ^ (n - 1)
	end
	return sum * (boost or 1)
end

function FuelLogic.step(
	sim: Sim,
	saved: Saved,
	survey: Survey,
	dt: number,
	rng: () -> number,
	cfg: any,
	boost: number?
): { Event }
	local events: { Event } = {}
	local open = if survey.missing then {} else survey.bays
	local stay = {}
	local busy = {}
	for _, car in sim.cars do
		car.t -= dt
		local gone = not survey.bays[car.bay]
		if car.state == "out" then
			if car.t > 0 and not gone then
				table.insert(stay, car)
				busy[car.bay] = true
			end
			continue
		end
		if gone then
			-- A baia, a bomba ou a rua saiu: o carro vai embora sem pagar.
			table.insert(events, { kind = "gone", id = car.id, bay = car.bay })
			continue
		end
		if car.t <= 0 then
			if car.state == "drive" then
				local l = math.min(car.want, FuelLogic.free(saved, sim))
				if l <= 0 or not open[car.bay] then
					car.state, car.t = "out", car.drive
					table.insert(events, { kind = "leave", id = car.id, bay = car.bay })
				else
					car.state, car.l, car.t = "fill", l, l / cfg.FLOW
					table.insert(
						events,
						{ kind = "fill", id = car.id, bay = car.bay, l = l, seconds = car.t }
					)
				end
			elseif car.state == "fill" then
				car.state, car.t = "pay", cfg.PAY_SECONDS
				table.insert(events, { kind = "pay", id = car.id, bay = car.bay })
			else
				-- A reserva é só em memória: se o tanque mudou por fora (troca para
				-- o perfil de teste), vende o que houver e nunca fica negativo.
				car.l = math.min(car.l, saved.l)
				local amount = car.l * cfg.PRICE
				car.state, car.t = "out", car.drive
				if amount > 0 then
					saved.l -= car.l
					saved.n += 1
					saved.r += amount
					saved.c += FuelLogic.cost(car.l, cfg)
					table.insert(
						events,
						{ kind = "sale", id = car.id, bay = car.bay, l = car.l, amount = amount }
					)
				end
				table.insert(events, { kind = "leave", id = car.id, bay = car.bay })
			end
		end
		table.insert(stay, car)
		busy[car.bay] = true
	end
	sim.cars = stay

	local idle, count = {}, 0
	for pid in open do
		count += 1
		if not busy[pid] then
			table.insert(idle, pid)
		end
	end
	table.sort(idle)
	-- Sem combustível para um carro, ninguém entra.
	if count == 0 or FuelLogic.free(saved, sim) < cfg.MIN_LITERS then
		sim.acc = 0
		return events
	end
	sim.acc = math.min(1, sim.acc + FuelLogic.demand(count, cfg, boost) / 60 * dt)
	if sim.acc >= 1 and #idle > 0 then
		sim.acc -= 1
		sim.seq += 1
		local bay = idle[1 + math.floor(rng() * #idle) % #idle]
		local span = cfg.MAX_LITERS - cfg.MIN_LITERS + 1
		table.insert(sim.cars, {
			id = sim.seq,
			bay = bay,
			state = "drive",
			t = cfg.DRIVE_SECONDS,
			drive = cfg.DRIVE_SECONDS,
			want = math.min(cfg.MAX_LITERS, cfg.MIN_LITERS + math.floor(rng() * span)),
			l = 0,
		})
		table.insert(events, { kind = "arrive", id = sim.seq, bay = bay })
	end
	return events
end

-- O desenho diz quanto tempo o carro leva até a bomba.
function FuelLogic.setDrive(sim: Sim, id: number, seconds: number)
	for _, car in sim.cars do
		if car.id == id then
			car.t, car.drive = seconds, seconds
		end
	end
end

return FuelLogic
