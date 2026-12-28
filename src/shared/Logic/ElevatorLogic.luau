--!strict
--[[
	ElevatorLogic: a cabine de um elevador, pura e testável.

	A cabine atende um pedido por vez, na ordem de chegada. Quem pede no mesmo
	andar para o mesmo destino embarca junto, até a lotação. Fases:
	  idle  -> parada no andar `floor`, portas fechadas
	  fetch -> indo buscar o pedido da frente (portas abrem ao chegar)
	  ride  -> levando quem embarcou até o destino
	Eventos de step:
	  { kind = "board",   who = {...}, floor }    portas abrem para embarcar
	  { kind = "arrive",  who = {...}, floor }    desembarque no destino
	  { kind = "timeout", who }                    esperou demais na fila
	O servidor confere em cada evento se a pessoa ainda está na parada; quem
	sumiu é tirado (cancel) e a cabine segue com os outros.
]]

local ElevatorLogic = {}

ElevatorLogic.PER_FLOOR = 1.2 -- segundos por andar
ElevatorLogic.DOORS = 1.5 -- portas abrindo e fechando
ElevatorLogic.CAPACITY = 4
ElevatorLogic.QUEUE_MAX = 12
ElevatorLogic.WAIT_MAX = 60

export type Request = { who: any, from: number, to: number, at: number }
export type Event = { kind: string, who: any, floor: number? }
export type Car = {
	floor: number,
	phase: string,
	queue: { Request },
	riders: { any },
	target: number,
	dest: number,
	untilT: number,
	fromT: number,
	fromFloor: number,
}

function ElevatorLogic.new(floor: number?): Car
	return {
		floor = floor or 0,
		phase = "idle",
		queue = {},
		riders = {},
		target = floor or 0,
		dest = floor or 0,
		untilT = 0,
		fromT = 0,
		fromFloor = floor or 0,
	}
end

local function travel(from: number, to: number): number
	return math.abs(to - from) * ElevatorLogic.PER_FLOOR + ElevatorLogic.DOORS
end

function ElevatorLogic.isQueued(car: Car, who: any): boolean
	for _, r in car.queue do
		if r.who == who then
			return true
		end
	end
	return table.find(car.riders, who) ~= nil
end

-- Posição na fila (1 = próximo); 0 se já está na cabine; nil se não está.
function ElevatorLogic.position(car: Car, who: any): number?
	if table.find(car.riders, who) then
		return 0
	end
	for n, r in car.queue do
		if r.who == who then
			return n
		end
	end
	return nil
end

function ElevatorLogic.request(
	car: Car,
	who: any,
	from: number,
	to: number,
	now: number
): (boolean, string?)
	if from == to then
		return false, "same_floor"
	end
	if ElevatorLogic.isQueued(car, who) then
		return false, "already"
	end
	if #car.queue >= ElevatorLogic.QUEUE_MAX then
		return false, "queue_full"
	end
	table.insert(car.queue, { who = who, from = from, to = to, at = now })
	return true, nil
end

function ElevatorLogic.cancel(car: Car, who: any)
	for n = #car.queue, 1, -1 do
		if car.queue[n].who == who then
			table.remove(car.queue, n)
		end
	end
	local i = table.find(car.riders, who)
	if i then
		table.remove(car.riders, i)
	end
end

-- Altura da cabine agora, em andares (fracionário durante a viagem).
function ElevatorLogic.level(car: Car, now: number): number
	if car.phase == "idle" then
		return car.floor
	end
	local total = car.untilT - car.fromT - ElevatorLogic.DOORS
	if total <= 0 then
		return car.target
	end
	local k = math.clamp((now - car.fromT) / total, 0, 1)
	return car.fromFloor + (car.target - car.fromFloor) * k
end

local function moveTo(car: Car, target: number, now: number)
	car.fromFloor = car.floor
	car.fromT = now
	car.target = target
	car.untilT = now + travel(car.floor, target)
end

function ElevatorLogic.step(car: Car, now: number): { Event }
	local events: { Event } = {}
	-- Quem esperou demais sai da fila (a cabine pode ter travado num pedido).
	for n = #car.queue, 1, -1 do
		local r = car.queue[n]
		if now - r.at > ElevatorLogic.WAIT_MAX and not (car.phase ~= "idle" and n == 1) then
			table.remove(car.queue, n)
			table.insert(events, { kind = "timeout", who = r.who })
		end
	end
	if car.phase == "idle" then
		local first = car.queue[1]
		if first then
			car.phase = "fetch"
			car.dest = first.to
			moveTo(car, first.from, now)
		end
	elseif car.phase == "fetch" and now >= car.untilT then
		car.floor = car.target
		local first = car.queue[1]
		if not first then
			car.phase = "idle"
			return events
		end
		-- Embarca quem está neste andar indo para o mesmo destino.
		local who = {}
		for n = #car.queue, 1, -1 do
			local r = car.queue[n]
			if r.from == car.floor and r.to == first.to then
				table.insert(who, 1, r.who)
				table.remove(car.queue, n)
			end
		end
		while #who > ElevatorLogic.CAPACITY do
			local extra = table.remove(who) :: any
			table.insert(car.queue, 1, { who = extra, from = car.floor, to = first.to, at = now })
		end
		car.riders = who
		car.phase = "ride"
		car.dest = first.to
		moveTo(car, first.to, now)
		table.insert(events, { kind = "board", who = table.clone(who), floor = car.floor })
	elseif car.phase == "ride" and now >= car.untilT then
		car.floor = car.target
		car.phase = "idle"
		local who = car.riders
		car.riders = {}
		if #who > 0 then
			table.insert(events, { kind = "arrive", who = who, floor = car.floor })
		end
	end
	return events
end

return ElevatorLogic
