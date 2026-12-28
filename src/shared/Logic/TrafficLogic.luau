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

-- Quantos carros cabem na avenida.
function TrafficLogic.count(route: Route): number
	return math.max(1, math.floor(route.length * 2 / TrafficLogic.PER_STUDS))
end

-- Posição e direção do carro `index` de `total` no instante `time`.
-- Faixa da direita no sentido do movimento (mão brasileira).
function TrafficLogic.position(
	route: Route,
	index: number,
	total: number,
	time: number
): (number, number, number, number)
	local loop = route.length * 2
	local s = (time * TrafficLogic.SPEED + loop * (index - 1) / total) % loop
	local x, z, dx, dz
	if s < route.length then
		x, z, dx, dz = along(route, s)
	else
		x, z, dx, dz = along(route, loop - s)
		dx, dz = -dx, -dz
	end
	-- Direita do sentido (dx, dz) no plano X/Z do Roblox: (-dz, dx).
	return x - dz * TrafficLogic.LANE, z + dx * TrafficLogic.LANE, dx, dz
end

return TrafficLogic
