--!strict
--[[
	Parking: rede de ruas do terreno e estado de cada vaga.

	- check: regra de colocação (o servidor decide, o cliente pinta o
	  holograma). Recusa só o que é impossível: vaga fora do asfalto, sem os
	  três blocos de manobra ou com algo em cima deles.
	- survey: estado de TODAS as vagas numa busca só, a partir da rua. Vaga sem
	  ligação com a rua pode existir, mas fica inoperante com o motivo.
	- find: primeira vaga livre com caminho, para o carro do cliente.

	O carro anda por centros de célula com 3 × 3 células de asfalto livres em
	volta (sem objeto e sem parede no meio). Módulo PURO: catálogo e BuildLogic
	chegam por parâmetro; só a configuração Infra é lida daqui.
]]

local Infra = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Infra)
	else (require :: any)("../Config/Infra")

local Parking = {}

export type Reason =
	"ground" -- não está sobre asfalto de estacionamento
	| "maneuver" -- faltam blocos de asfalto na entrada
	| "obstacle" -- algo ocupa a entrada ou a própria vaga
	| "disconnected" -- nenhuma rua liga a vaga à rua pública
export type Point = { x: number, z: number, f: number }
export type State = { ok: boolean, reason: Reason?, route: { Point }? }

-- Lado da entrada (-Z do modelo) para cada giro: DIRS[r + 1].
local DIRS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }
-- Folga em volta da grade: a rampa do meio-fio fica em z negativo.
local PAD = 4

type Net = {
	size: number,
	floors: { [number]: any }, -- chave -> Surface
	blocked: { [number]: string }, -- chave -> pid
	wallH: { [number]: string }, -- parede no lado -Z da célula
	wallV: { [number]: string }, -- parede no lado -X da célula
	spots: { string },
}

local function key(size: number, x: number, z: number, f: number): number
	local span = size + 2 * PAD
	return (f * span + z + PAD) * span + x + PAD
end

local function onApron(size: number, x: number, z: number, f: number): boolean
	local mid = size // 2
	return f == 0
		and z < 0
		and z >= -Infra.MANEUVER_CELLS
		and x >= mid + Infra.STREET_FROM
		and x <= mid + Infra.STREET_TO
end

-- Lê o layout uma vez.
local function network(layout: { [string]: any }, catalog: any, build: any, size: number): Net
	local net: Net = { size = size, floors = {}, blocked = {}, wallH = {}, wallV = {}, spots = {} }
	for pid, e in layout do
		local item = catalog.get(e.i)
		if not item then
			continue
		end
		local f = e.f or 0
		if item.layer == "edge" then
			if not Infra.VEHICLE_OPENINGS[e.i] then
				for _, c in build.cells(item, e.x, e.z, e.r) do
					local x, z, r = c[1], c[2], e.r % 4
					if r == 0 or r == 2 then
						net.wallH[key(size, x, if r == 2 then z + 1 else z, f)] = pid
					else
						net.wallV[key(size, if r == 1 then x + 1 else x, z, f)] = pid
					end
				end
			end
			continue
		end
		if Infra.SPOTS[e.i] then
			table.insert(net.spots, pid)
		end
		local isFloor = item.layer == "floor"
		if not isFloor and (item.layer ~= "object" or Infra.DRIVE_OVER[e.i]) then
			continue
		end
		for _, c in build.cells(item, e.x, e.z, e.r) do
			if isFloor then
				net.floors[key(size, c[1], c[2], f)] = Infra.surface(e.i)
			elseif item.special == "elevator" then
				for level = 0, 9 do
					net.blocked[key(size, c[1], c[2], level)] = pid
				end
			else
				net.blocked[key(size, c[1], c[2], f)] = pid
			end
		end
	end
	table.sort(net.spots)
	return net
end

local function drivable(net: Net, x: number, z: number, f: number): boolean
	local s = net.floors[key(net.size, x, z, f)]
	return (s ~= nil and s.vehicles) or onApron(net.size, x, z, f)
end

-- Primeira parede ou objeto dentro do retângulo de células (nil = livre).
-- `own` é a própria vaga, que não conta como obstáculo.
local function obstacleIn(
	net: Net,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	f: number,
	own: string?
): string?
	for x = x0, x1 do
		for z = z0, z1 do
			local k = key(net.size, x, z, f)
			local hit = net.blocked[k]
			if hit and hit ~= own then
				return hit
			end
			if z > z0 and net.wallH[k] then
				return net.wallH[k]
			end
			if x > x0 and net.wallV[k] then
				return net.wallV[k]
			end
		end
	end
	return nil
end

export type Area = { x0: number, z0: number, x1: number, z1: number }

-- Retângulo da vaga e da faixa de manobra, em células.
function Parking.areas(item: any, x: number, z: number, r: number): (Area, Area)
	local w, d = item.w, item.d
	if r % 2 == 1 then
		w, d = d, w
	end
	local spot = { x0 = x, z0 = z, x1 = x + w - 1, z1 = z + d - 1 }
	local dir = DIRS[r % 4 + 1]
	local n = Infra.MANEUVER_CELLS
	local lane = table.clone(spot)
	if dir[1] == 1 then
		lane.x0, lane.x1 = spot.x1 + 1, spot.x1 + n
	elseif dir[1] == -1 then
		lane.x0, lane.x1 = spot.x0 - n, spot.x0 - 1
	elseif dir[2] == 1 then
		lane.z0, lane.z1 = spot.z1 + 1, spot.z1 + n
	else
		lane.z0, lane.z1 = spot.z0 - n, spot.z0 - 1
	end
	return spot, lane
end

-- Problema físico da vaga (nil = nenhum) e a peça que atrapalha, se houver.
local function problem(
	net: Net,
	item: any,
	x: number,
	z: number,
	f: number,
	r: number,
	pid: string?
): (Reason?, string?)
	local spot, lane = Parking.areas(item, x, z, r)
	local paved, bare = 0, 0
	for cx = spot.x0, spot.x1 do
		for cz = spot.z0, spot.z1 do
			local s = net.floors[key(net.size, cx, cz, f)]
			if s and s.parking then
				paved += 1
			elseif s == nil then
				bare += 1
			end
		end
	end
	local total = item.w * item.d
	-- Vaga de antes desta regra (já instalada, no térreo, sem piso nenhum):
	-- ela traz o próprio asfalto e continua valendo.
	local ownPad = pid ~= nil and f == 0 and bare == total
	if paved < total and not ownPad then
		return "ground", nil
	end
	for cx = lane.x0, lane.x1 do
		for cz = lane.z0, lane.z1 do
			if not drivable(net, cx, cz, f) then
				return "maneuver", nil
			end
		end
	end
	local hit = obstacleIn(
		net,
		math.min(spot.x0, lane.x0),
		math.min(spot.z0, lane.z0),
		math.max(spot.x1, lane.x1),
		math.max(spot.z1, lane.z1),
		f,
		pid
	)
	if hit then
		return "obstacle", hit
	end
	return nil, nil
end

-- Busca em largura da rua para dentro: chave do centro -> nó com o anterior.
local function reach(net: Net): { [number]: any }
	local size = net.size
	local seen: { [number]: any } = {}
	local queue = {}
	local function visit(x: number, z: number, f: number, prev: any)
		local k = key(size, x, z, f)
		if seen[k] ~= nil then
			return
		end
		for dx = -1, 1 do
			for dz = -1, 1 do
				if not drivable(net, x + dx, z + dz, f) then
					return
				end
			end
		end
		if obstacleIn(net, x - 1, z - 1, x + 1, z + 1, f) then
			return
		end
		local node = { x = x, z = z, f = f, prev = prev }
		seen[k] = node
		table.insert(queue, node)
	end
	-- Do meio da rampa para os lados: o caminho preferido é o central.
	local mid = size // 2
	for _, x in { mid, mid - 1, mid + 1, mid - 2 } do
		visit(x, -2, 0, nil)
	end
	local i = 1
	while i <= #queue do
		local p = queue[i]
		for _, d in DIRS do
			visit(p.x + d[1], p.z + d[2], p.f, p)
		end
		i += 1
	end
	return seen
end

local function stateOf(net: Net, seen: { [number]: any }, catalog: any, pid: string, e: any): State
	local item = catalog.get(e.i)
	local f, r = e.f or 0, e.r % 4
	local why = problem(net, item, e.x, e.z, f, r, pid)
	if why then
		return { ok = false, reason = why }
	end
	local spot, lane = Parking.areas(item, e.x, e.z, r)
	local node = seen[key(net.size, (lane.x0 + lane.x1) // 2, (lane.z0 + lane.z1) // 2, f)]
	if not node then
		return { ok = false, reason = "disconnected" }
	end
	local route = { { x = (spot.x0 + spot.x1) // 2, z = (spot.z0 + spot.z1) // 2, f = f } }
	while node do
		table.insert(route, { x = node.x, z = node.z, f = node.f })
		node = node.prev
	end
	-- Da rua até a vaga.
	local n = #route
	for i = 1, n // 2 do
		route[i], route[n - i + 1] = route[n - i + 1], route[i]
	end
	return { ok = true, route = route }
end

-- Pode colocar a vaga aqui? Devolve o motivo da recusa e a peça que atrapalha.
function Parking.check(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number,
	itemId: string,
	x: number,
	z: number,
	f: number,
	r: number
): (Reason?, string?)
	local item = catalog.get(itemId)
	if not item or not Infra.SPOTS[itemId] then
		return nil, nil
	end
	return problem(network(layout, catalog, build, size), item, x, z, f, r, nil)
end

-- Blocos da faixa de manobra, um a um, para o holograma: ok = asfalto livre.
function Parking.freeCells(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number,
	itemId: string,
	x: number,
	z: number,
	f: number,
	r: number
): { { x: number, z: number, ok: boolean } }
	local net = network(layout, catalog, build, size)
	local _, lane = Parking.areas(catalog.get(itemId), x, z, r)
	local out = {}
	for cx = lane.x0, lane.x1 do
		for cz = lane.z0, lane.z1 do
			local ok = drivable(net, cx, cz, f) and not net.blocked[key(size, cx, cz, f)]
			table.insert(out, { x = cx, z = cz, ok = ok })
		end
	end
	return out
end

-- Estado de cada vaga do terreno: { [pid] = { ok, reason, route } }.
function Parking.survey(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number
): { [string]: State }
	local net = network(layout, catalog, build, size)
	local out: { [string]: State } = {}
	if #net.spots == 0 then
		return out
	end
	local seen = reach(net)
	for _, pid in net.spots do
		out[pid] = stateOf(net, seen, catalog, pid, layout[pid])
	end
	return out
end

function Parking.find(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number,
	occupied: { [string]: any }
): { pid: string, route: { Point } }?
	local net = network(layout, catalog, build, size)
	local seen: { [number]: any }? = nil
	for _, pid in net.spots do
		if not occupied[pid] then
			seen = seen or reach(net)
			local state = stateOf(net, seen :: any, catalog, pid, layout[pid])
			if state.ok then
				return { pid = pid, route = state.route :: { Point } }
			end
		end
	end
	return nil
end

--[[
	Cabe a manobra? Vaga a 90° do corredor, entrada de frente. O carro anda
	encostado no lado oposto à vaga e o eixo traseiro faz um arco de raio R até
	alinhar com ela; quem mais avança para o lado é a quina dianteira externa.
	Curva mais aberta avança menos, mas entra mais fundo: testa os raios entre
	o mínimo do veículo e o que ainda cabe na profundidade da vaga. Studs.
]]
function Parking.fits(vehicle: any, spotWidth: number, spotDepth: number, aisle: number): boolean
	local margin = 0.3
	local half = spotWidth / 2
	if vehicle.w + 2 * margin > math.min(aisle, spotWidth) then
		return false
	end
	local front = vehicle.wheelbase + (vehicle.l - vehicle.wheelbase) / 2
	local radius = vehicle.wheelbase / math.tan(math.rad(vehicle.steer))
	-- Da linha do eixo traseiro no corredor até a boca da vaga.
	local toMouth = aisle - margin - vehicle.w / 2
	while radius - toMouth + front <= spotDepth - 2 do
		local outer = math.sqrt((radius + vehicle.w / 2) ^ 2 + front ^ 2)
		-- Curva terminada ainda no corredor: na boca a quina já recuou.
		local before = math.max(0, toMouth - radius)
		if math.sqrt(math.max(0, outer ^ 2 - before ^ 2)) - radius <= half then
			return true
		end
		radius += 0.25
	end
	return false
end

return Parking
