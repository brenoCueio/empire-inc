--!strict
--[[
	AccessRoute: caminho a pé entre duas células da planta, com portas,
	escadas e, para a equipe, porta de doca. Usa a mesma grade que decide se
	um objeto tem acesso (Logic/Access): se o Diagnóstico diz que dá para
	chegar, aqui sai o caminho.

	Serve de reserva quando o PathfindingService falha. Não usa elevador nem
	rampa de carro. Módulo PURO.
]]

local Access = if script ~= nil then require(script.Parent.Access) else (require :: any)("./Access")

local AccessRoute = {}

export type Cell = { x: number, z: number, f: number }
-- x, z em células (o centro da célula n é n + 0,5); level em andares, com
-- fração no meio da escada; stairs = ponto numa das pontas da escada.
export type Point = { x: number, z: number, f: number, level: number, stairs: boolean? }

type Link = { to: number, cost: number, points: { Point } }

local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
local SNAP = 3 -- células: quanto o ponto pedido pode estar dentro de um objeto
local BODY = 0.3 -- células: meia largura do corpo ao cortar caminho

-- Fila de prioridade mínima (custo, nó).
local function push(heap: { { number } }, cost: number, node: number)
	table.insert(heap, { cost, node })
	local i = #heap
	while i > 1 do
		local up = i // 2
		if heap[up][1] <= heap[i][1] then
			break
		end
		heap[up], heap[i] = heap[i], heap[up]
		i = up
	end
end

local function pop(heap: { { number } }): { number }
	local top = heap[1]
	local last = table.remove(heap) :: { number }
	if #heap > 0 then
		heap[1] = last
		local i = 1
		while true do
			local l, r, best = i * 2, i * 2 + 1, i
			if heap[l] and heap[l][1] < heap[best][1] then
				best = l
			end
			if heap[r] and heap[r][1] < heap[best][1] then
				best = r
			end
			if best == i then
				break
			end
			heap[best], heap[i] = heap[i], heap[best]
			i = best
		end
	end
	return top
end

--[[
	Pontos do caminho, do primeiro depois da partida até a célula de chegada.
	nil + motivo: "from" ou "to" (sem célula livre por perto) ou "path" (não
	existe ligação a pé).
]]
function AccessRoute.find(
	state: Access.State,
	layout: { [string]: any },
	deps: Access.Deps,
	from: Cell,
	to: Cell,
	who: string
): ({ Point }?, string?)
	local size = deps.size
	local span = size + 2
	local function id(x: number, z: number, f: number): number
		return (f * span + z + 1) * span + x + 1
	end
	local function cell(n: number): (number, number, number)
		local x = n % span - 1
		local row = n // span
		return x, row % span - 1, row // span
	end
	local function free(x: number, z: number, f: number): boolean
		local fl = state.floors[f]
		return fl ~= nil and Access.free(fl, size, f, x, z)
	end
	local function open(x: number, z: number, f: number, dx: number, dz: number): boolean
		local pid = Access.wall(state.floors[f], size, x, z, dx, dz)
		if not pid then
			return true
		end
		local e = layout[pid]
		return who == "staff" and e ~= nil and e.i == "dock_door"
	end
	-- Célula livre mais perto, sem atravessar parede. Fora do terreno vale a
	-- calçada em volta.
	local function snap(c: Cell): number?
		if not state.floors[c.f] then
			return nil
		end
		local sx, sz = math.clamp(c.x, -1, size), math.clamp(c.z, -1, size)
		local queue = { { sx, sz } }
		local seen = { [id(sx, sz, c.f)] = true }
		local i = 1
		while queue[i] do
			local x, z = queue[i][1], queue[i][2]
			i += 1
			if free(x, z, c.f) then
				return id(x, z, c.f)
			end
			for _, d in STEPS do
				local nx, nz = x + d[1], z + d[2]
				local n = id(nx, nz, c.f)
				if
					math.abs(nx - sx) + math.abs(nz - sz) <= SNAP
					and nx >= -1
					and nz >= -1
					and nx <= size
					and nz <= size
					and not seen[n]
					and open(x, z, c.f, d[1], d[2])
				then
					seen[n] = true
					table.insert(queue, { nx, nz })
				end
			end
		end
		return nil
	end
	local start, goal = snap(from), snap(to)
	if not start then
		return nil, "from"
	elseif not goal then
		return nil, "to"
	end

	-- Escadas: cada célula livre do pé liga à célula livre mais perto da saída.
	local links: { [number]: { Link } } = {}
	local function link(a: number, l: Link)
		links[a] = links[a] or {}
		table.insert(links[a], l)
	end
	for f, fl in state.floors do
		if not state.floors[f + 1] then
			continue
		end
		for _, pid in fl.stairs do
			local e = layout[pid]
			if not e then
				continue -- a planta mudou depois da última conta
			end
			local function ends(side: string, level: number): { { number } }
				local out = {}
				for _, c in Access.sideCells(deps, e, side) do
					local x, z = c[1] + c[3], c[2] + c[4]
					if free(x, z, level) and open(c[1], c[2], level, c[3], c[4]) then
						-- célula de fora e o ponto na beirada da escada
						table.insert(out, { x, z, c[1] + 0.5 + c[3] / 2, c[2] + 0.5 + c[4] / 2 })
					end
				end
				return out
			end
			local tops = ends("back", f + 1)
			for _, low in ends("front", f) do
				local best, far = nil, math.huge
				for _, up in tops do
					local d = math.abs(up[1] - low[1]) + math.abs(up[2] - low[2])
					if d < far then
						best, far = up, d
					end
				end
				if best then
					local foot: Point = { x = low[3], z = low[4], f = f, level = f, stairs = true }
					local head: Point =
						{ x = best[3], z = best[4], f = f + 1, level = f + 1, stairs = true }
					local a, b = id(low[1], low[2], f), id(best[1], best[2], f + 1)
					link(a, { to = b, cost = far, points = { foot, head } })
					link(b, { to = a, cost = far, points = { head, foot } })
				end
			end
		end
	end

	-- A*: a distância em quadras nunca passa do custo real, nem entre andares
	-- (a escada custa a distância entre as duas pontas).
	local gx, gz = cell(goal)
	local function guess(n: number): number
		local x, z = cell(n)
		return math.abs(x - gx) + math.abs(z - gz)
	end
	local cost: { [number]: number } = { [start] = 0 }
	local prev: { [number]: number } = {}
	local via: { [number]: { Point } } = {}
	local done: { [number]: boolean } = {}
	local heap: { { number } } = {}
	push(heap, guess(start), start)
	while #heap > 0 and not done[goal] do
		local n = pop(heap)[2]
		if done[n] then
			continue
		end
		done[n] = true
		local x, z, f = cell(n)
		local function reach(m: number, step: number, points: { Point }?)
			local c = cost[n] + step
			if not done[m] and (cost[m] == nil or c < cost[m]) then
				cost[m], prev[m] = c, n
				via[m] = points :: any
				push(heap, c + guess(m), m)
			end
		end
		for _, d in STEPS do
			if free(x + d[1], z + d[2], f) and open(x, z, f, d[1], d[2]) then
				reach(id(x + d[1], z + d[2], f), 1)
			end
		end
		for _, l in links[n] or {} do
			reach(l.to, l.cost, l.points)
		end
	end
	if not done[goal] then
		return nil, "path"
	end

	-- Trechos a pé (um por andar), separados pelos pontos das escadas.
	local rough: { Point } = {}
	local n: number? = goal
	while n do
		local x, z, f = cell(n)
		table.insert(rough, 1, { x = x + 0.5, z = z + 0.5, f = f, level = f })
		if via[n] then
			table.insert(rough, 1, via[n][2])
			table.insert(rough, 1, via[n][1])
		end
		n = prev[n]
	end
	-- Reta livre para o corpo: segue as duas bordas, célula por célula.
	local function clear(a: Point, b: Point): boolean
		local dx, dz = b.x - a.x, b.z - a.z
		local length = math.sqrt(dx * dx + dz * dz)
		if length < 1e-6 then
			return true
		end
		local count = math.ceil(length / 0.1)
		for side = -1, 1 do
			local ox, oz = -dz / length * BODY * side, dx / length * BODY * side
			local px, pz = math.floor(a.x + ox), math.floor(a.z + oz)
			for k = 0, count do
				local x = math.floor(a.x + ox + dx * k / count)
				local z = math.floor(a.z + oz + dz * k / count)
				if not free(x, z, a.f) then
					return false
				elseif x ~= px and z ~= pz then
					return false -- passou exatamente numa quina
				elseif (x ~= px or z ~= pz) and not open(px, pz, a.f, x - px, z - pz) then
					return false
				end
				px, pz = x, z
			end
		end
		return true
	end
	local out: { Point } = {}
	local i = 1
	while i < #rough do
		local j = i + 1
		if not rough[i].stairs and not rough[j].stairs then
			-- Vai até o ponto mais longe que se alcança em linha reta.
			local k = j + 1
			while rough[k] and not rough[k].stairs do
				if clear(rough[i], rough[k]) then
					j = k
				end
				k += 1
			end
		end
		table.insert(out, rough[j])
		i = j
	end
	if #out == 0 then
		table.insert(out, rough[1]) -- já está na célula de chegada
	end
	return out, nil
end

return AccessRoute
