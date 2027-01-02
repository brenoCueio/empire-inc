--!strict
--[[
	TrafficLogic: trânsito decorativo da cidade (fila 24), sem Roblox.

	Cada carro anda numa avenida em circuito: vai pela faixa da direita até
	o fim e volta pela outra faixa. A posição é só uma função do relógio do
	servidor (workspace:GetServerTimeNow), então todos os jogadores veem o
	mesmo trânsito sem tráfego de rede. Carros da mesma avenida andam na
	mesma velocidade e começam espaçados: nunca se alcançam.
]]

local TrafficLogic = {}

TrafficLogic.SPEED = 26 -- studs/s
TrafficLogic.LANE = 6.5 -- centro da faixa (carros estacionados ficam mais junto da calçada)
TrafficLogic.PER_STUDS = 520 -- um carro a cada tantos studs de avenida (ida + volta)
TrafficLogic.MIN_GAP = 60

export type Route = { points: { { number } }, cum: { number }, length: number }

function TrafficLogic.route(points: { { number } }): Route
	local cum = { 0 }
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		cum[i] = cum[i - 1] + math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
	end
	return { points = points, cum = cum, length = cum[#cum] }
end

-- Ponto a `s` studs do início do traçado, com direção unitária (dx, dz).
local function along(route: Route, s: number): (number, number, number, number)
	local cum, pts = route.cum, route.points
	s = math.clamp(s, 0, route.length)
	local lo, hi = 1, #cum
	while hi - lo > 1 do
		local mid = (lo + hi) // 2
		if cum[mid] <= s then
			lo = mid
		else
			hi = mid
		end
	end
	local a, b = pts[lo], pts[hi]
	local seg = cum[hi] - cum[lo]
	local k = if seg > 0 then (s - cum[lo]) / seg else 0
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local len = math.sqrt(dx * dx + dz * dz)
	if len > 0 then
		dx, dz = dx / len, dz / len
	else
		dx, dz = 0, 1
	end
	return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, dx, dz
end

TrafficLogic.along = along

-- Quantos carros cabem na avenida.
function TrafficLogic.count(route: Route): number
	return math.max(1, math.floor(route.length * 2 / TrafficLogic.PER_STUDS))
end

-- Ponto da volta `u` (0 a 2 × comprimento): ida até o fim, volta pela outra
-- faixa. Faixa da direita no sentido do movimento (mão brasileira).
function TrafficLogic.at(route: Route, u: number): (number, number, number, number)
	local loop = route.length * 2
	u = u % loop
	local x, z, dx, dz
	if u < route.length then
		x, z, dx, dz = along(route, u)
	else
		x, z, dx, dz = along(route, loop - u)
		dx, dz = -dx, -dz
	end
	-- Direita do sentido (dx, dz) no plano X/Z do Roblox: (-dz, dx).
	return x - dz * TrafficLogic.LANE, z + dx * TrafficLogic.LANE, dx, dz
end

-- Ponto da volta do carro `index` de `total` no instante `time`, sem
-- semáforo (posição de partida de todos os clientes).
function TrafficLogic.startU(route: Route, index: number, total: number, time: number): number
	local loop = route.length * 2
	return (time * TrafficLogic.SPEED + loop * (index - 1) / total) % loop
end

-- Posição e direção do carro `index` de `total` no instante `time`.
function TrafficLogic.position(
	route: Route,
	index: number,
	total: number,
	time: number
): (number, number, number, number)
	return TrafficLogic.at(route, TrafficLogic.startU(route, index, total, time))
end

--[[
	Semáforos (fila 24, parte 3). Um cruzamento junta duas avenidas: onde os
	traçados se cortam ou onde uma avenida começa ou termina sobre a outra
	(T). A fase vem do relógio do servidor, igual para todos: a avenida 1 tem
	verde 0-11 s, amarelo 11-14 s e vermelho 14-32 s; a avenida 2 abre aos 16 s.
	Nunca há verde (ou amarelo) para as duas ao mesmo tempo, e 2 s de
	vermelho geral deixam o último carro do amarelo sair do cruzamento.

	Os carros passam a ser simulados no cliente (stepCars): param na faixa de
	retenção no vermelho, freiam no amarelo se ainda dá, mantêm distância do
	carro da frente e não entram no cruzamento sem espaço do outro lado. A
	partida sai do relógio; depois das paradas cada cliente pode ver os carros
	um pouco adiante ou atrás (é decoração, não vai pela rede).
]]

TrafficLogic.CYCLE = 32
TrafficLogic.GREEN = 11
TrafficLogic.YELLOW = 3
TrafficLogic.BOX = 22 -- metade do cruzamento ao longo da via (rua 36 + folga)
TrafficLogic.CAR = 13 -- comprimento do carro
TrafficLogic.GAP = 18 -- centro a centro, carro parado atrás de outro
TrafficLogic.BRAKE = 28 -- studs/s²
TrafficLogic.ACCEL = 14 -- studs/s²
TrafficLogic.JOIN = 30 -- ponta de avenida a menos disso de outra = cruzamento em T

export type Crossing = {
	id: number,
	x: number,
	z: number,
	routes: { number }, -- índices das duas avenidas
	s: { number }, -- distância ao longo de cada uma
	offset: number,
}

export type Gate = { crossing: number, side: number, u: number }

export type Car = { route: number, u: number, v: number, index: number }

export type Sim = {
	routes: { Route },
	crossings: { Crossing },
	gates: { [number]: { Gate } }, -- por avenida
	cars: { Car },
	byRoute: { [number]: { Car } },
}

local function nearest(route: Route, x: number, z: number): (number, number)
	local best, bestS = math.huge, 0
	local pts, cum = route.points, route.cum
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local vx, vz = b[1] - a[1], b[2] - a[2]
		local len2 = vx * vx + vz * vz
		local k = if len2 > 0
			then math.clamp(((x - a[1]) * vx + (z - a[2]) * vz) / len2, 0, 1)
			else 0
		local px, pz = a[1] + vx * k, a[2] + vz * k
		local d = math.sqrt((x - px) ^ 2 + (z - pz) ^ 2)
		if d < best then
			best, bestS = d, cum[i] + (cum[i + 1] - cum[i]) * k
		end
	end
	return best, bestS
end

-- Cruzamentos entre as avenidas: cortes de traçado e pontas em T.
function TrafficLogic.crossings(routes: { Route }): { Crossing }
	local list: { Crossing } = {}
	local function add(x: number, z: number, ra: number, sa: number, rb: number, sb: number)
		for _, c in list do
			if (c.x - x) ^ 2 + (c.z - z) ^ 2 < (TrafficLogic.BOX * 2) ^ 2 then
				return
			end
		end
		local id = #list + 1
		table.insert(list, {
			id = id,
			x = x,
			z = z,
			routes = { ra, rb },
			s = { sa, sb },
			offset = (id * 7) % TrafficLogic.CYCLE,
		})
	end
	for a = 1, #routes do
		for b = a + 1, #routes do
			local ra, rb = routes[a], routes[b]
			-- Pontas em T (de a sobre b e de b sobre a).
			for _, sEnd in { 0, ra.length } do
				local x, z = along(ra, sEnd)
				local d, s2 = nearest(rb, x, z)
				if d <= TrafficLogic.JOIN then
					add(x, z, a, sEnd, b, s2)
				end
			end
			for _, sEnd in { 0, rb.length } do
				local x, z = along(rb, sEnd)
				local d, s2 = nearest(ra, x, z)
				if d <= TrafficLogic.JOIN then
					add(x, z, a, s2, b, sEnd)
				end
			end
			-- Traçados que se cortam.
			local pa, pb = ra.points, rb.points
			for i = 1, #pa - 1 do
				for j = 1, #pb - 1 do
					local p, q = pa[i], pa[i + 1]
					local r, w = pb[j], pb[j + 1]
					local d1x, d1z = q[1] - p[1], q[2] - p[2]
					local d2x, d2z = w[1] - r[1], w[2] - r[2]
					local den = d1x * d2z - d1z * d2x
					if math.abs(den) > 1e-9 then
						local tA = ((r[1] - p[1]) * d2z - (r[2] - p[2]) * d2x) / den
						local tB = ((r[1] - p[1]) * d1z - (r[2] - p[2]) * d1x) / den
						if tA >= 0 and tA <= 1 and tB >= 0 and tB <= 1 then
							add(
								p[1] + d1x * tA,
								p[2] + d1z * tA,
								a,
								ra.cum[i] + (ra.cum[i + 1] - ra.cum[i]) * tA,
								b,
								rb.cum[j] + (rb.cum[j + 1] - rb.cum[j]) * tB
							)
						end
					end
				end
			end
		end
	end
	return list
end

-- "green", "yellow" ou "red" para o lado `side` (1 ou 2) do cruzamento.
function TrafficLogic.signal(crossing: Crossing, side: number, time: number): string
	local t = (time + crossing.offset) % TrafficLogic.CYCLE
	if side == 2 then
		t = (t + TrafficLogic.CYCLE / 2) % TrafficLogic.CYCLE
	end
	if t < TrafficLogic.GREEN then
		return "green"
	elseif t < TrafficLogic.GREEN + TrafficLogic.YELLOW then
		return "yellow"
	end
	return "red"
end

-- Pontos da volta (u) em que a avenida passa pelo cruzamento: ida e volta;
-- numa ponta em T, só o retorno (u = 0 ou = comprimento).
local function gatesOf(route: Route, s: number): { number }
	local loop = route.length * 2
	if s <= TrafficLogic.BOX then
		return { loop }
	elseif s >= route.length - TrafficLogic.BOX then
		return { route.length }
	end
	return { s, loop - s }
end

function TrafficLogic.newSim(routes: { Route }, time: number): Sim
	local crossings = TrafficLogic.crossings(routes)
	local gates: { [number]: { Gate } } = {}
	for r = 1, #routes do
		gates[r] = {}
	end
	for _, c in crossings do
		for side = 1, 2 do
			local r = c.routes[side]
			for _, u in gatesOf(routes[r], c.s[side]) do
				table.insert(gates[r], { crossing = c.id, side = side, u = u })
			end
		end
	end
	local cars: { Car } = {}
	local byRoute: { [number]: { Car } } = {}
	for r, route in routes do
		byRoute[r] = {}
		local total = TrafficLogic.count(route)
		for k = 1, total do
			local car = {
				route = r,
				u = TrafficLogic.startU(route, k, total, time),
				v = TrafficLogic.SPEED,
				index = k,
			}
			table.insert(cars, car)
			table.insert(byRoute[r], car)
		end
	end
	return { routes = routes, crossings = crossings, gates = gates, cars = cars, byRoute = byRoute }
end

-- Distância para a frente, na volta, de `from` até `to`.
local function ahead(from: number, to: number, loop: number): number
	return (to - from) % loop
end

-- Dentro do cruzamento (até BOX do centro, na volta)?
function TrafficLogic.inBox(route: Route, u: number, gateU: number): boolean
	local loop = route.length * 2
	local d = math.abs((u - gateU + loop / 2) % loop - loop / 2)
	return d < TrafficLogic.BOX
end

-- Avança todos os carros `dt` segundos no instante `time`.
function TrafficLogic.stepCars(sim: Sim, time: number, dt: number)
	for r, route in sim.routes do
		local loop = route.length * 2
		local list = sim.byRoute[r]
		local n = #list
		for i, car in list do
			-- Limite de avanço: carro da frente (a lista segue a ordem da volta,
			-- e ninguém ultrapassa).
			local limit = math.huge
			if n > 1 then
				local leader = list[i % n + 1]
				limit = ahead(car.u, leader.u, loop) - TrafficLogic.GAP
			end
			for _, g in sim.gates[r] do
				local stopU = g.u - TrafficLogic.BOX - TrafficLogic.CAR / 2
				local dist = ahead(car.u, stopU, loop)
				if dist < loop / 2 then
					local light = TrafficLogic.signal(sim.crossings[g.crossing], g.side, time)
					local stoppingDistance = car.v * car.v / (2 * TrafficLogic.BRAKE)
					local mustStop = light == "red"
						or (light == "yellow" and dist > stoppingDistance)
					-- Não entra sem espaço do outro lado (não tranca o cruzamento).
					if not mustStop and n > 1 then
						local leader = list[i % n + 1]
						local exitU = g.u + TrafficLogic.BOX + TrafficLogic.CAR / 2
						if
							ahead(car.u, leader.u, loop)
							< ahead(car.u, exitU, loop) + TrafficLogic.GAP
						then
							mustStop = true
						end
					end
					if mustStop then
						limit = math.min(limit, dist)
					end
				end
			end
			limit = math.max(0, limit)
			-- Velocidade que ainda permite parar no limite.
			local target = math.min(TrafficLogic.SPEED, math.sqrt(2 * TrafficLogic.BRAKE * limit))
			if car.v < target then
				car.v = math.min(target, car.v + TrafficLogic.ACCEL * dt)
			else
				car.v = target
			end
			local move = math.min(car.v * dt, limit)
			car.u = (car.u + move) % loop
		end
	end
end

return TrafficLogic
