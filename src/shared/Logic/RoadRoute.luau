--!strict
--[[
	RoadRoute: caminho pelas ruas da cidade, sem Roblox (V50).

	Monta uma rede com os traçados das avenidas (City.ROADS), liga uma rua à
	outra onde elas se encontram e em volta da praça, e acha o caminho mais
	curto. Serve à rota no mapa, à seta do mundo e ao caminhão de entrega.
	Pontos são { x, z } em studs.
]]

local TrafficLogic: any = if script ~= nil
	then require(script.Parent.TrafficLogic)
	else (require :: any)("./TrafficLogic")

local RoadRoute = {}

export type Point = { number }
export type Network = { points: { Point }, links: { { number } } }

local JOIN = 48 -- pontos de ruas diferentes a menos disso se ligam
local SPACING = 40

local function dist(a: Point, b: Point): number
	return math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
end

-- `paths`: traçado de cada rua. `plaza`: raio do anel que liga as avenidas
-- que terminam na praça central (0 = sem anel).
function RoadRoute.network(paths: { { Point } }, plaza: number): Network
	local points: { Point } = {}
	local links: { { number } } = {}
	local owner: { number } = {}
	local function add(p: Point, road: number): number
		table.insert(points, p)
		table.insert(links, {})
		table.insert(owner, road)
		return #points
	end
	local function link(a: number, b: number)
		table.insert(links[a], b)
		table.insert(links[b], a)
	end
	for road, path in paths do
		local last = add(path[1], road)
		for i = 2, #path do
			if dist(points[last], path[i]) >= SPACING or i == #path then
				local n = add(path[i], road)
				link(last, n)
				last = n
			end
		end
	end
	if plaza > 0 then
		local first: number? = nil
		local last: number? = nil
		for k = 0, 15 do
			local a = k * math.pi / 8
			local n = add({ math.cos(a) * plaza, math.sin(a) * plaza }, 0)
			if last then
				link(last, n)
			end
			first = first or n
			last = n
		end
		link(last :: number, first :: number)
	end
	for a = 1, #points do
		for b = a + 1, #points do
			if owner[a] ~= owner[b] and dist(points[a], points[b]) <= JOIN then
				link(a, b)
			end
		end
	end
	return { points = points, links = links }
end

-- Ponto da rede mais perto, no meio do trecho se for o caso.
local function enter(net: Network, p: Point): (Point, number, number)
	local best, bestD, bestA, bestB = net.points[1], math.huge, 1, 1
	for a, links in net.links do
		for _, b in links do
			if b > a then
				local pa, pb = net.points[a], net.points[b]
				local dx, dz = pb[1] - pa[1], pb[2] - pa[2]
				local len = dx * dx + dz * dz
				local k = if len > 0
					then math.clamp(((p[1] - pa[1]) * dx + (p[2] - pa[2]) * dz) / len, 0, 1)
					else 0
				local q = { pa[1] + dx * k, pa[2] + dz * k }
				local d = dist(p, q)
				if d < bestD then
					best, bestD, bestA, bestB = q, d, a, b
				end
			end
		end
	end
	return best, bestA, bestB
end

function RoadRoute.find(net: Network, from: Point, to: Point): { Point }
	if dist(from, to) < 150 then
		return { from, to }
	end
	local start, sa, sb = enter(net, from)
	local goal, ga, gb = enter(net, to)
	if sa == ga and sb == gb then
		return { from, start, goal, to }
	end
	local cost: { [number]: number } = {
		[sa] = dist(start, net.points[sa]),
		[sb] = dist(start, net.points[sb]),
	}
	local back: { [number]: number } = {}
	local done: { [number]: boolean } = {}
	while true do
		local at, best = nil :: number?, math.huge
		for n, c in cost do
			if not done[n] and c < best then
				at, best = n, c
			end
		end
		if not at then
			break
		end
		done[at] = true
		for _, n in net.links[at] do
			local c = best + dist(net.points[at], net.points[n])
			if c < (cost[n] or math.huge) then
				cost[n] = c
				back[n] = at
			end
		end
	end
	local ca = (cost[ga] or math.huge) + dist(net.points[ga], goal)
	local cb = (cost[gb] or math.huge) + dist(net.points[gb], goal)
	local last: number? = if ca <= cb then ga else gb
	if math.min(ca, cb) == math.huge then
		return { from, to } -- rede partida: linha reta
	end
	local reversed: { Point } = { to, goal }
	while last do
		table.insert(reversed, net.points[last])
		last = back[last]
	end
	table.insert(reversed, start)
	table.insert(reversed, from)
	local out = {}
	for i = #reversed, 1, -1 do
		table.insert(out, reversed[i])
	end
	return out
end

-- Onde o jogador está no caminho: quanto falta, o desvio até o caminho e o
-- ponto `ahead` studs adiante (para onde a seta aponta).
function RoadRoute.progress(path: { Point }, p: Point, ahead: number): (number, number, Point)
	local route = TrafficLogic.route(path)
	local best, off = 0, math.huge
	for i = 1, #path - 1 do
		local a, b = path[i], path[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local len = dx * dx + dz * dz
		local k = if len > 0
			then math.clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dz) / len, 0, 1)
			else 0
		local d = dist(p, { a[1] + dx * k, a[2] + dz * k })
		if d < off then
			off = d
			best = route.cum[i] + k * math.sqrt(len)
		end
	end
	local x, z = TrafficLogic.along(route, best + ahead)
	return route.length - best + off, off, { x, z }
end

-- Veículo que entrega: sai do fornecedor a tempo de chegar com `eta` = 0. O
-- motorista da frota vai buscar antes de voltar (`round`). nil = ainda
-- carregando no fornecedor ou parado lá.
function RoadRoute.vehicleAt(
	path: { Point }, -- fornecedor -> empresa
	eta: number,
	total: number,
	round: boolean,
	speed: number
): (number, number, number, number, boolean)
	local route = TrafficLogic.route(path)
	-- Nunca mais devagar que o necessário nem mais rápido que o prazo permite.
	local leg = math.min(route.length / speed, if round then total * 0.45 else total * 0.9)
	local s, forward = 0, true
	if eta <= leg then
		s = route.length * (1 - eta / leg)
	elseif round and total - eta < leg then
		s = route.length * (1 - (total - eta) / leg)
		forward = false
	end
	local x, z, dx, dz = TrafficLogic.along(route, s)
	if not forward then
		dx, dz = -dx, -dz
	end
	-- Faixa da direita no sentido do movimento.
	local lane = TrafficLogic.LANE
	return x - dz * lane, z + dx * lane, dx, dz, s > 0
end

return RoadRoute
