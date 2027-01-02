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

local Ramps = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Ramps)
	else (require :: any)("../Config/Ramps")
local RampPath = if script ~= nil
	then require(script.Parent.RampPath)
	else (require :: any)("./RampPath")

local Parking = {}

export type Reason =
	"ground" -- não está sobre asfalto de estacionamento
	| "maneuver" -- faltam blocos de asfalto na entrada
	| "obstacle" -- algo ocupa a entrada ou a própria vaga
	| "disconnected" -- nenhuma rua liga a vaga à rua pública
	| "noexit" -- dá para entrar, mas não para voltar à rua (rampas de mão única)
-- y = altura em studs acima do térreo (só em rampa e andar de cima).
export type Point = { x: number, z: number, f: number, y: number? }
-- exit: caminho da vaga até a rua, só quando não é a entrada ao contrário.
export type State = {
	ok: boolean,
	reason: Reason?,
	hit: string?,
	route: { Point }?,
	exit: { Point }?,
}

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
	ramps: { string },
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
	local net: Net =
		{ size = size, floors = {}, blocked = {}, wallH = {}, wallV = {}, spots = {}, ramps = {} }
	-- Andares por onde um carro pode passar: a rua, os que têm asfalto e as
	-- bocas das rampas. Paredes e móveis dos outros não atrapalham ninguém, e
	-- num prédio cheio são a maior parte das peças.
	local drive: { [number]: boolean } = { [0] = true }
	for _, e in layout do
		local item = catalog.get(e.i)
		if item and item.special == "ramp" then
			drive[e.f or 0] = true
			drive[(e.f or 0) + 1] = true
		elseif item and item.layer == "floor" and not drive[e.f or 0] then
			local s = Infra.surface(e.i)
			if s and (s.vehicles or s.parking) then
				drive[e.f or 0] = true
			end
		end
	end
	for pid, e in layout do
		local item = catalog.get(e.i)
		if not item then
			continue
		end
		local f = e.f or 0
		if not drive[f] and not Infra.SPOTS[e.i] and item.special ~= "elevator" then
			continue
		end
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
		if Infra.stop(e.i) then
			table.insert(net.spots, pid)
		end
		if item.special == "ramp" then
			table.insert(net.ramps, pid)
		end
		local isFloor = item.layer == "floor"
		if not isFloor and (item.layer ~= "object" or Infra.DRIVE_OVER[e.i]) then
			continue
		end
		for _, c in build.cells(item, e.x, e.z, e.r) do
			if isFloor then
				net.floors[key(size, c[1], c[2], f)] = Infra.surface(e.i)
			elseif item.special == "elevator" then
				for level = Infra.LOWEST_LEVEL, 9 do
					net.blocked[key(size, c[1], c[2], level)] = pid
				end
			else
				net.blocked[key(size, c[1], c[2], f)] = pid
			end
		end
	end
	table.sort(net.spots)
	table.sort(net.ramps)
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
	pid: string?,
	old: boolean?
): (Reason?, string?)
	local spot, lane = Parking.areas(item, x, z, r)
	local paved = 0
	for cx = spot.x0, spot.x1 do
		for cz = spot.z0, spot.z1 do
			local s = net.floors[key(net.size, cx, cz, f)]
			if s and s.parking then
				paved += 1
			end
		end
	end
	-- Vaga de antes desta regra (marca `o`, perfil v11): traz o próprio
	-- asfalto e continua valendo enquanto não sair do lugar.
	if paved < item.w * item.d and not (old and f == 0) then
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

-- O carro (3 × 3 células) cabe com o centro aqui?
local function clear(net: Net, x: number, z: number, f: number): boolean
	for dx = -1, 1 do
		for dz = -1, 1 do
			if not drivable(net, x + dx, z + dz, f) then
				return false
			end
		end
	end
	return obstacleIn(net, x - 1, z - 1, x + 1, z + 1, f) == nil
end

type Port = { x: number, z: number, f: number }
type Link = { pid: string, from: Port, to: Port, oneWay: boolean, points: { Point } }

-- Pistas das rampas: de `from` (embaixo) a `to` (em cima), nos centros de
-- célula em que o carro entra e sai. Boca fechada por parede não liga nada.
local function linksOf(net: Net, layout: { [string]: any }, catalog: any): { Link }
	local out: { Link } = {}
	for _, pid in net.ramps do
		local e = layout[pid]
		local item = catalog.get(e.i)
		local f = e.f or 0
		for _, lane in Ramps.ITEMS[e.i].lanes do
			local samples = RampPath.samples(lane)
			local points: { Point } = {}
			for _, s in samples do
				local x, z = RampPath.toGrid(item, e, s.x, s.z)
				table.insert(points, {
					x = x - 0.5,
					z = z - 0.5,
					f = if s.h < 1 then f else f + 1,
					y = (f + s.h) * item.h,
				})
			end
			-- Centro da área livre encostada na boca da rampa.
			local function port(s: any, out1: number, level: number): (Port, boolean)
				local x, z = RampPath.toGrid(item, e, s.x + s.dx * out1, s.z + s.dz * out1)
				local bx, bz = RampPath.toGrid(item, e, s.x - s.dx * out1, s.z - s.dz * out1)
				local cx, cz = math.floor(x), math.floor(z)
				local ix, iz = math.floor(bx), math.floor(bz)
				-- Do meio da área livre até uma célula para dentro da rampa,
				-- na largura do carro: nenhuma parede no caminho.
				local sideX = if ix == cx then 1 else 0
				local sideZ = if iz == cz then 1 else 0
				local open = obstacleIn(
					net,
					math.min(cx, ix) - sideX,
					math.min(cz, iz) - sideZ,
					math.max(cx, ix) + sideX,
					math.max(cz, iz) + sideZ,
					level,
					pid
				) == nil
				return { x = cx, z = cz, f = level }, open
			end
			local from, openA = port(samples[1], -1.5, f)
			local to, openB = port(samples[#samples], 1.5, f + 1)
			if openA and openB then
				if lane.dir ~= "down" then
					table.insert(out, {
						pid = pid,
						from = from,
						to = to,
						oneWay = lane.dir == "up",
						points = points,
					})
				end
				if lane.dir ~= "up" then
					local back = {}
					for i = #points, 1, -1 do
						table.insert(back, points[i])
					end
					table.insert(out, {
						pid = pid,
						from = to,
						to = from,
						oneWay = lane.dir == "down",
						points = back,
					})
				end
			end
		end
	end
	return out
end

-- Busca em largura a partir da rua: chave do centro -> nó com o anterior.
-- reverse = true anda contra a mão das rampas: acha de onde se CHEGA à rua.
local function reach(net: Net, links: { Link }, reverse: boolean): { [number]: any }
	local size = net.size
	local seen: { [number]: any } = {}
	local queue = {}
	local jumps: { [number]: { Link } } = {}
	for _, link in links do
		local start = if reverse then link.to else link.from
		local k = key(size, start.x, start.z, start.f)
		jumps[k] = jumps[k] or {}
		table.insert(jumps[k], link)
	end
	local function visit(x: number, z: number, f: number, prev: any, via: { Point }?)
		local k = key(size, x, z, f)
		if seen[k] ~= nil or not clear(net, x, z, f) then
			return
		end
		local node = { x = x, z = z, f = f, prev = prev, via = via }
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
		for _, link in jumps[key(size, p.x, p.z, p.f)] or {} do
			local goal = if reverse then link.from else link.to
			visit(goal.x, goal.z, goal.f, p, link.points)
		end
		i += 1
	end
	return seen
end

type Roads = { links: { Link }, inward: { [number]: any }, outward: { [number]: any } }

local function roads(net: Net, layout: { [string]: any }, catalog: any): Roads
	local links = linksOf(net, layout, catalog)
	local inward = reach(net, links, false)
	local outward = inward
	for _, link in links do
		if link.oneWay then
			outward = reach(net, links, true)
			break
		end
	end
	return { links = links, inward = inward, outward = outward }
end

local function level(p: any): Point
	return { x = p.x, z = p.z, f = p.f, y = if p.f ~= 0 then p.f * Infra.FLOOR_HEIGHT else nil }
end

local function flipped(points: { Point }): { Point }
	local out = {}
	for i = #points, 1, -1 do
		table.insert(out, points[i])
	end
	return out
end

-- Do nó até a rua, seguindo os anteriores. Os pontos da rampa vêm na ordem
-- de quem anda; `reverse` diz se a busca foi contra a mão.
local function trail(node: any, reverse: boolean): { Point }
	local out: { Point } = {}
	while node do
		table.insert(out, level(node))
		if node.via then
			for _, p in if reverse then node.via else flipped(node.via) do
				table.insert(out, p)
			end
		end
		node = node.prev
	end
	return out
end

local function stateOf(net: Net, map: Roads, catalog: any, pid: string, e: any): State
	local item = catalog.get(e.i)
	local f, r = e.f or 0, e.r % 4
	local why, hit = problem(net, item, e.x, e.z, f, r, pid, e.o)
	if why then
		return { ok = false, reason = why, hit = hit }
	end
	local spot, lane = Parking.areas(item, e.x, e.z, r)
	local k = key(net.size, (lane.x0 + lane.x1) // 2, (lane.z0 + lane.z1) // 2, f)
	local node, leave = map.inward[k], map.outward[k]
	if not node then
		return { ok = false, reason = "disconnected" }
	elseif not leave then
		return { ok = false, reason = "noexit" }
	end
	local center = level({ x = (spot.x0 + spot.x1) // 2, z = (spot.z0 + spot.z1) // 2, f = f })
	local back = trail(node, false)
	table.insert(back, 1, center)
	local exit: { Point }? = nil
	if map.outward ~= map.inward then
		exit = trail(leave, true)
		table.insert(exit :: { Point }, 1, center)
	end
	return { ok = true, route = flipped(back), exit = exit }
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
	if not item or not Infra.stop(itemId) then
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

-- O carro cabe com o centro nesta célula do térreo? Lê o layout uma vez (para
-- quem faz a própria busca: DriveThruLogic).
function Parking.open(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number
): (number, number) -> boolean
	local net = network(layout, catalog, build, size)
	local known: { [number]: boolean } = {}
	return function(x: number, z: number): boolean
		if z < -2 or x < 1 or x > size - 2 or z > size - 2 then
			return false
		end
		local k = key(size, x, z, 0)
		if known[k] == nil then
			known[k] = clear(net, x, z, 0)
		end
		return known[k]
	end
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
	local map = roads(net, layout, catalog)
	for _, pid in net.spots do
		out[pid] = stateOf(net, map, catalog, pid, layout[pid])
	end
	return out
end

-- Blocos de asfalto livres que cada boca da rampa precisa (holograma).
function Parking.rampCells(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number,
	e: any
): { { x: number, z: number, f: number, ok: boolean } }
	local net = network(layout, catalog, build, size)
	local item = catalog.get(e.i)
	local out = {}
	for _, lane in Ramps.ITEMS[e.i].lanes do
		local samples = RampPath.samples(lane)
		for step, s in { samples[1], samples[#samples] } do
			local f = (e.f or 0) + step - 1
			local ahead = if step == 1 then -1.5 else 1.5
			local x, z = RampPath.toGrid(item, e, s.x + s.dx * ahead, s.z + s.dz * ahead)
			for dx = -1, 1 do
				for dz = -1, 1 do
					local cx, cz = math.floor(x) + dx, math.floor(z) + dz
					local ok = drivable(net, cx, cz, f) and not net.blocked[key(size, cx, cz, f)]
					table.insert(out, { x = cx, z = cz, f = f, ok = ok })
				end
			end
		end
	end
	return out
end

-- Rampas sem uso: { [pid] = true } quando alguma ponta não chega à rua.
function Parking.looseRamps(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number
): { [string]: boolean }
	local net = network(layout, catalog, build, size)
	local out: { [string]: boolean } = {}
	if #net.ramps == 0 then
		return out
	end
	local map = roads(net, layout, catalog)
	for _, pid in net.ramps do
		out[pid] = true
	end
	for _, link in map.links do
		local a = map.inward[key(size, link.from.x, link.from.z, link.from.f)]
			or map.outward[key(size, link.from.x, link.from.z, link.from.f)]
		local b = map.inward[key(size, link.to.x, link.to.z, link.to.f)]
			or map.outward[key(size, link.to.x, link.to.z, link.to.f)]
		if a and b then
			out[link.pid] = nil
		end
	end
	return out
end

-- Primeira vaga livre que funciona, para o carro do cliente. only: só esta
-- vaga ou baia (a busca comum nunca para numa baia de abastecimento).
function Parking.find(
	layout: { [string]: any },
	catalog: any,
	build: any,
	size: number,
	occupied: { [string]: any },
	only: string?,
	-- Mesma tabela para vários carros do mesmo instante (layout igual): as ruas
	-- são calculadas uma vez só.
	shared: { net: any, map: any }?
): { pid: string, route: { Point }, exit: { Point }? }?
	local kept: { net: any, map: any } = shared or {}
	kept.net = kept.net or network(layout, catalog, build, size)
	local net: Net = kept.net
	for _, pid in net.spots do
		local mine = if only then pid == only else Infra.SPOTS[layout[pid].i] ~= nil
		if mine and not occupied[pid] then
			kept.map = kept.map or roads(net, layout, catalog)
			local state = stateOf(net, kept.map, catalog, pid, layout[pid])
			if state.ok then
				return { pid = pid, route = state.route :: { Point }, exit = state.exit }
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

-- Quantos trechos do começo da saída o carro faz de ré: os que seguem reto
-- desde o centro da vaga. Na primeira curva ele já está de frente.
function Parking.backing(exit: { Point }): number
	if #exit < 2 then
		return 0
	end
	local dx, dz = exit[2].x - exit[1].x, exit[2].z - exit[1].z
	for i = 2, #exit - 1 do
		local ex, ez = exit[i + 1].x - exit[i].x, exit[i + 1].z - exit[i].z
		if math.abs(dx * ez - dz * ex) > 1e-3 or dx * ex + dz * ez < 0 then
			return i - 1
		end
	end
	return #exit - 1
end

return Parking
