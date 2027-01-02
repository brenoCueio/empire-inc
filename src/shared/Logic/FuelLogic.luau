--!strict
--[[
	FuelLogic: regras do posto de combustível. Módulo PURO (recebe Config.Fuel).

	Salvo em profile.shop.fuel (chave opcional, sem subir a versão):
	  l    litros no tanque
	  due  pedidos a caminho { at = hora da chegada, l = litros }
	  n, r, c  carros atendidos, faturamento e custo do combustível vendido
	  s    (opcional) serviços sem combustível: { [tipo] = { n, r } }
	Só em memória: os carros (Sim). O litro sai do tanque e o dinheiro entra no
	mesmo instante, no fim do pagamento; antes disso fica só reservado.

	Ciclo do carro: drive -> fill -> pay -> out -> some.
]]

local FuelLogic = {}

export type Order = { at: number, l: number }
export type Count = { n: number, r: number }
export type Saved = {
	l: number,
	due: { Order },
	n: number,
	r: number,
	c: number,
	s: { [string]: Count }?,
}
export type Car = {
	id: number,
	bay: string,
	kind: string, -- "fuel" ou um tipo de Fuel.SERVICES
	state: string,
	t: number,
	drive: number, -- segundos da rua até a bomba
	want: number,
	l: number, -- reservado (0 = ainda nada)
}
export type Sim = { cars: { Car }, seq: number, acc: { [string]: number } }
export type Survey = {
	bays: { [string]: string }, -- baia em uso -> equipamento dela
	kinds: { [string]: string }, -- baia em uso -> serviço
	count: { [string]: number }, -- baias em uso por serviço
	lure: number, -- cobertura e totem de preços (1 = nenhum)
	total: number, -- baias construídas
	capacity: number,
	missing: string?, -- "bay" | "pump" | "tank" | "access"; nil = pode vender
	-- (combustível; os outros serviços só precisam da baia)
}
export type Event = {
	kind: string, -- arrive, fill, pay, sale, leave, gone
	id: number,
	bay: string,
	service: string?,
	l: number?,
	seconds: number?,
	amount: number?,
}

function FuelLogic.new(): Saved
	return { l = 0, due = {}, n = 0, r = 0, c = 0 }
end

function FuelLogic.newSim(): Sim
	return { cars = {}, seq = 0, acc = {} }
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
	if saved.s ~= nil then
		if type(saved.s) ~= "table" then
			return false
		end
		for kind, c in saved.s do
			if type(kind) ~= "string" or type(c) ~= "table" then
				return false
			elseif not whole(c.n, 0) or not whole(c.r, 0) then
				return false
			end
		end
	end
	for _, o in saved.due do
		if type(o) ~= "table" or not whole(o.at, 0) or not whole(o.l, 1) then
			return false
		end
	end
	return true
end

-- Cada baia usa um equipamento encostado nela (dos lados ou no fundo), e cada
-- equipamento atende uma baia. off: baias que carro nenhum alcança ({ [pid] = true }).
function FuelLogic.survey(
	layout: { [string]: any },
	catalog: any,
	build: any,
	bays: { [string]: any },
	areas: (any, number, number, number) -> (any, any),
	cfg: any,
	off: { [string]: boolean }?
): Survey
	local out: Survey = { bays = {}, kinds = {}, count = {}, lure = 1, total = 0, capacity = 0 }
	local list, pumps = {}, {}
	local fuelPumps, sign = 0, false
	local shade: { [string]: boolean } = {}
	for pid, e in layout do
		if type(e) ~= "table" then
			continue
		end
		if bays[e.i] then
			table.insert(list, pid)
		elseif cfg.EQUIPMENT[e.i] then
			table.insert(pumps, pid)
			fuelPumps += if cfg.PUMPS[e.i] then 1 else 0
		elseif cfg.CANOPIES[e.i] then
			for _, c in build.cells(catalog.get(e.i), e.x, e.z, e.r) do
				shade[`{e.f or 0}:{c[1]}:{c[2]}`] = true
			end
		elseif cfg.SIGNS[e.i] then
			sign = true
		end
		out.capacity += cfg.TANKS[e.i] or 0
	end
	table.sort(list)
	table.sort(pumps)
	out.total = #list
	local taken = {}
	local blocked = false
	local working, covered = 0, 0
	local function use(pid: string, equipment: string, kind: string, spot: any)
		out.bays[pid], out.kinds[pid] = equipment, kind
		out.count[kind] = (out.count[kind] or 0) + 1
		working += 1
		local x, z = (spot.x0 + spot.x1) // 2, (spot.z0 + spot.z1) // 2
		if shade[`{layout[pid].f or 0}:{x}:{z}`] then
			covered += 1
		end
	end
	for _, pid in list do
		if off and off[pid] then
			blocked = true
			continue
		end
		local e = layout[pid]
		local spot, lane = areas(catalog.get(e.i), e.x, e.z, e.r)
		if cfg.SELF[e.i] then
			use(pid, pid, cfg.SELF[e.i], spot)
			continue
		end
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
				use(pid, pump, cfg.EQUIPMENT[p.i], spot)
				break
			end
		end
	end
	if working > 0 then
		out.lure += cfg.CANOPY_LURE * covered / working
	end
	out.lure += if sign then cfg.SIGN_LURE else 0
	if #list == 0 then
		out.missing = "bay"
	elseif fuelPumps == 0 and out.capacity == 0 then
		-- Posto só de serviços: não falta nada de combustível.
		out.missing = if working > 0 then nil elseif blocked then "access" else "pump"
	elseif fuelPumps == 0 then
		out.missing = "pump"
	elseif out.capacity == 0 then
		out.missing = "tank"
	elseif not out.count.fuel then
		out.missing = if blocked then "access" else "pump"
	end
	return out
end

-- Litros que ainda não estão prometidos a um carro na bomba.
function FuelLogic.free(saved: Saved, sim: Sim): number
	local free = saved.l
	for _, car in sim.cars do
		if car.kind == "fuel" and (car.state == "fill" or car.state == "pay") then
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

-- Carros por minuto de um serviço, com essa quantidade de baias.
function FuelLogic.demand(bays: number, cfg: any, boost: number?, kind: string?): number
	local sum = 0
	local service = cfg.SERVICES[kind or "fuel"]
	local pull = if service then service.pull else cfg.PULL
	for n = 1, bays do
		sum += pull * cfg.SAME ^ (n - 1)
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
	boost: number?,
	attended: boolean? -- frentista trabalhando
): { Event }
	local events: { Event } = {}
	local function open(bay: string): boolean
		local kind = survey.kinds[bay]
		return kind ~= nil and (kind ~= "fuel" or survey.missing == nil)
	end
	local stay = {}
	local busy = {}
	for _, car in sim.cars do
		car.t -= dt
		local gone = survey.kinds[car.bay] ~= car.kind
		local service = cfg.SERVICES[car.kind]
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
				local l = if service
					then car.want
					else math.min(car.want, FuelLogic.free(saved, sim))
				if l <= 0 or not open(car.bay) then
					car.state, car.t = "out", car.drive
					table.insert(events, { kind = "leave", id = car.id, bay = car.bay })
				else
					car.state, car.l = "fill", l
					car.t = if service
						then service.seconds or l / (service.flow or 1)
						else l / (cfg.FLOW * (if attended then cfg.HELP_FLOW else 1))
					table.insert(events, {
						kind = "fill",
						id = car.id,
						bay = car.bay,
						service = car.kind,
						l = l,
						seconds = car.t,
					})
				end
			elseif car.state == "fill" then
				car.state = "pay"
				car.t = if attended and not service then 0 else cfg.PAY_SECONDS
				table.insert(events, { kind = "pay", id = car.id, bay = car.bay })
			elseif service then
				local amount = car.l * service.price
				car.state, car.t = "out", car.drive
				saved.s = saved.s or {}
				local all = saved.s :: { [string]: Count }
				all[car.kind] = all[car.kind] or { n = 0, r = 0 }
				all[car.kind].n += 1
				all[car.kind].r += amount
				table.insert(events, {
					kind = "sale",
					id = car.id,
					bay = car.bay,
					service = car.kind,
					l = car.l,
					amount = amount,
				})
				table.insert(events, { kind = "leave", id = car.id, bay = car.bay })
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
					table.insert(events, {
						kind = "sale",
						id = car.id,
						bay = car.bay,
						service = "fuel",
						l = car.l,
						amount = amount,
					})
				end
				table.insert(events, { kind = "leave", id = car.id, bay = car.bay })
			end
		end
		table.insert(stay, car)
		busy[car.bay] = true
	end
	sim.cars = stay

	local idle: { [string]: { string } } = {}
	for bay, kind in survey.kinds do
		if open(bay) and not busy[bay] then
			idle[kind] = idle[kind] or {}
			table.insert(idle[kind], bay)
		end
	end
	for _, kind in cfg.ORDER_KINDS do
		local service = cfg.SERVICES[kind]
		local count = survey.count[kind] or 0
		-- Sem combustível para um carro, ninguém entra.
		local dry = not service
			and (survey.missing ~= nil or FuelLogic.free(saved, sim) < cfg.MIN_LITERS)
		if count == 0 or dry then
			sim.acc[kind] = nil
			continue
		end
		local lure = (boost or 1) * survey.lure
		if not service and attended then
			lure *= cfg.HELP_PULL
		end
		local acc =
			math.min(1, (sim.acc[kind] or 0) + FuelLogic.demand(count, cfg, lure, kind) / 60 * dt)
		local free = idle[kind]
		if acc >= 1 and free then
			acc -= 1
			sim.seq += 1
			table.sort(free)
			local bay = free[1 + math.floor(rng() * #free) % #free]
			local low = if service then service.min else cfg.MIN_LITERS
			local high = if service then service.max else cfg.MAX_LITERS
			table.insert(sim.cars, {
				id = sim.seq,
				bay = bay,
				kind = kind,
				state = "drive",
				t = cfg.DRIVE_SECONDS,
				drive = cfg.DRIVE_SECONDS,
				want = math.min(high, low + math.floor(rng() * (high - low + 1))),
				l = 0,
			})
			table.insert(events, { kind = "arrive", id = sim.seq, bay = bay, service = kind })
		end
		sim.acc[kind] = acc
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
