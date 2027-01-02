--!strict
--[[
	Access: todo objeto funcional precisa ser alcançado por quem o usa.

	Cada andar vira uma grade de células livres dividida em áreas (células
	ligadas sem parede no meio). Escadas ligam áreas de andares vizinhos. Um
	objeto funciona quando a faixa de uso dele (Config/AccessNeeds) cai numa
	área ligada à rua. Como o caminho vale nos dois sentidos, quem consegue
	entrar também consegue sair.

	O estado guarda as áreas de cada andar: update() compara o layout com o da
	última vez e refaz só os andares que mudaram. `pause` é chamado no meio do
	trabalho para o servidor dividir o cálculo em vários quadros.
	Módulo PURO: catálogo e BuildLogic chegam por parâmetro.
]]

local AccessNeeds = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.AccessNeeds)
	else (require :: any)("../Config/AccessNeeds")
local Infra = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Infra)
	else (require :: any)("../Config/Infra")
local Store = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Store)
	else (require :: any)("../Config/Store")
local Parking = if script ~= nil
	then require(script.Parent.Parking)
	else (require :: any)("./Parking")

local Access = {}

export type Issue = {
	pid: string,
	item: string,
	-- blocked = algo na faixa de uso; path = faixa livre, mas fechada;
	-- floor = nenhuma escada chega ao andar; ground/maneuver/obstacle/
	-- disconnected = vaga (ver Parking).
	reason: string,
	role: string,
	stop: boolean, -- o objeto está inoperante (false = só aviso)
	hit: string?, -- pid do obstáculo, quando há um
}

export type Deps = { catalog: any, build: any, size: number }

export type Floor = {
	blocked: { [number]: string },
	tiles: { [number]: boolean },
	wallH: { [number]: string },
	wallV: { [number]: string },
	area: { [number]: number },
	docks: { string },
	stairs: { string },
}
export type State = {
	seen: { [string]: string },
	floors: { [number]: Floor },
	issues: { Issue },
	-- Andares a que se chega a pé da rua.
	arrives: { [number]: boolean },
	-- Andares a que se chega sem degrau (elevador): cadeira de rodas e
	-- carrinho de carga. Só aviso; não para nada.
	stepFree: { [number]: boolean },
	-- Quantos andares a última atualização refez (medição e testes).
	rebuilt: number,
}

-- Frente do item para cada giro (mesmo sentido de BuildLogic.frontBlocked).
local FRONT = { { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 0 } }
local STEPS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

function Access.new(): State
	return { seen = {}, floors = {}, issues = {}, arrives = {}, stepFree = {}, rebuilt = 0 }
end

-- A grade tem uma célula de folga em volta: a calçada em torno do terreno.
local function key(size: number, x: number, z: number): number
	return (z + 1) * (size + 2) + x + 1
end

local function wallBetween(fl: Floor, size: number, x: number, z: number, dx: number, dz: number)
	if dx == 1 then
		return fl.wallV[key(size, x + 1, z)]
	elseif dx == -1 then
		return fl.wallV[key(size, x, z)]
	elseif dz == 1 then
		return fl.wallH[key(size, x, z + 1)]
	end
	return fl.wallH[key(size, x, z)]
end

local function walkable(fl: Floor, size: number, f: number, x: number, z: number): boolean
	if x < -1 or z < -1 or x > size or z > size then
		return false
	end
	local k = key(size, x, z)
	return fl.blocked[k] == nil and (f == 0 or fl.tiles[k] == true)
end

local function buildFloor(layout: { [string]: any }, deps: Deps, f: number, pause: () -> ()): Floor
	local size = deps.size
	local fl: Floor = {
		blocked = {},
		tiles = {},
		wallH = {},
		wallV = {},
		area = {},
		docks = {},
		stairs = {},
	}
	for pid, e in layout do
		local item = deps.catalog.get(e.i)
		if not item then
			continue
		end
		local at = e.f or 0
		-- Vão do subsolo: no térreo não há chão em cima da escada ou da rampa.
		local well = f == 0 and at == -1 and (item.special == "stairs" or item.special == "ramp")
		if item.special == "elevator" or well then
			for _, c in deps.build.cells(item, e.x, e.z, e.r) do
				fl.blocked[key(size, c[1], c[2])] = pid
			end
		elseif at ~= f then
			continue
		elseif item.layer == "edge" then
			if e.i == "dock_door" then
				table.insert(fl.docks, pid)
			end
			if not Store.DOORS[e.i] and not AccessNeeds.OPEN_EDGES[e.i] then
				for _, c in deps.build.cells(item, e.x, e.z, e.r) do
					local x, z, r = c[1], c[2], e.r % 4
					if r == 0 or r == 2 then
						fl.wallH[key(size, x, if r == 2 then z + 1 else z)] = pid
					else
						fl.wallV[key(size, if r == 1 then x + 1 else x, z)] = pid
					end
				end
			end
		elseif item.layer == "floor" then
			if f ~= 0 then
				for _, c in deps.build.cells(item, e.x, e.z, e.r) do
					fl.tiles[key(size, c[1], c[2])] = true
				end
			end
		elseif item.layer == "object" then
			if item.special == "stairs" then
				table.insert(fl.stairs, pid)
			end
			if item.h > AccessNeeds.STEP_HEIGHT and not AccessNeeds.WALK_UNDER[e.i] then
				for _, c in deps.build.cells(item, e.x, e.z, e.r) do
					fl.blocked[key(size, c[1], c[2])] = pid
				end
			end
		end
	end
	pause()
	-- Áreas: preenche cada região livre com o mesmo número.
	local count = 0
	local queue: { number } = {}
	for z0 = -1, size do
		for x0 = -1, size do
			if fl.area[key(size, x0, z0)] or not walkable(fl, size, f, x0, z0) then
				continue
			end
			count += 1
			fl.area[key(size, x0, z0)] = count
			table.clear(queue)
			table.insert(queue, x0)
			table.insert(queue, z0)
			local i = 1
			while i < #queue do
				local x, z = queue[i], queue[i + 1]
				i += 2
				for _, d in STEPS do
					local nx, nz = x + d[1], z + d[2]
					if
						walkable(fl, size, f, nx, nz)
						and not fl.area[key(size, nx, nz)]
						and not wallBetween(fl, size, x, z, d[1], d[2])
					then
						fl.area[key(size, nx, nz)] = count
						table.insert(queue, nx)
						table.insert(queue, nz)
					end
				end
				if i % 2000 == 1 then
					pause()
				end
			end
		end
	end
	return fl
end

-- Consultas para quem procura caminho (Logic/AccessRoute). `free`: dá para
-- ficar de pé na célula. `wall`: pid do que fecha a passagem para o vizinho.
function Access.free(fl: Floor, size: number, f: number, x: number, z: number): boolean
	return walkable(fl, size, f, x, z)
end

function Access.wall(fl: Floor, size: number, x: number, z: number, dx: number, dz: number): string?
	return wallBetween(fl, size, x, z, dx, dz)
end

-- Células do lado de fora de um item: { x, z, dx, dz }, de dentro para fora.
function Access.sideCells(deps: Deps, e: any, side: string): { { number } }
	local item = deps.catalog.get(e.i)
	local cells = deps.build.cells(item, e.x, e.z, e.r)
	local inside: { [string]: boolean } = {}
	for _, c in cells do
		inside[`{c[1]},{c[2]}`] = true
	end
	local front = FRONT[e.r % 4 + 1]
	local dirs = if side == "front"
		then { front }
		elseif side == "back" then { { -front[1], -front[2] } }
		else STEPS
	local out = {}
	for _, d in dirs do
		for _, c in cells do
			local x, z = c[1] + d[1], c[2] + d[2]
			if not inside[`{x},{z}`] then
				table.insert(out, { c[1], c[2], d[1], d[2] })
			end
		end
	end
	return out
end

-- União de áreas: nó = andar * 100000 + área.
local function finder(parent: { [number]: number })
	local function find(n: number): number
		while parent[n] do
			n = parent[n]
		end
		return n
	end
	local function join(a: number, b: number)
		local ra, rb = find(a), find(b)
		if ra ~= rb then
			parent[ra] = rb
		end
	end
	return find, join
end

local function node(f: number, area: number): number
	return f * 100000 + area
end

local function evaluate(state: State, layout: { [string]: any }, deps: Deps): { Issue }
	local size = deps.size
	local floors = state.floors
	local findC, joinC = finder({})
	local findS, joinS = finder({})
	local findF, joinF = finder({}) -- sem degrau
	-- Áreas encostadas num lado do item, sem parede no meio.
	local function areasAt(e: any, f: number, side: string): { number }
		local fl = floors[f]
		local out = {}
		if fl then
			for _, c in Access.sideCells(deps, e, side) do
				local a = fl.area[key(size, c[1] + c[3], c[2] + c[4])]
				if a and not wallBetween(fl, size, c[1], c[2], c[3], c[4]) then
					table.insert(out, node(f, a))
				end
			end
		end
		return out
	end
	for f, fl in floors do
		for _, pid in fl.stairs do
			local e = layout[pid]
			local all = areasAt(e, f, "front")
			local bottom = #all
			for _, n in areasAt(e, f + 1, "back") do
				table.insert(all, n)
			end
			-- Só liga se der para usar as duas pontas.
			if bottom > 0 and #all > bottom then
				for i = 2, #all do
					joinC(all[1], all[i])
					joinS(all[1], all[i])
				end
			end
		end
		for _, pid in fl.docks do
			local e = layout[pid]
			local item = deps.catalog.get(e.i)
			local d = ({ { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } })[e.r % 4 + 1]
			for _, c in deps.build.cells(item, e.x, e.z, e.r) do
				local a = fl.area[key(size, c[1], c[2])]
				local b = fl.area[key(size, c[1] + d[1], c[2] + d[2])]
				if a and b then
					joinS(node(f, a), node(f, b))
					joinF(node(f, a), node(f, b))
				end
			end
		end
	end
	for _, e in layout do
		if deps.catalog.get(e.i).special == "elevator" then
			local first: number? = nil
			for f in floors do
				for _, n in areasAt(e, f, "front") do
					if first then
						joinF(first, n)
					else
						first = n
					end
				end
			end
		end
	end
	local street = floors[0] and floors[0].area[key(size, size // 2, -1)]
	local streetNode = if street then node(0, street) else -1
	local arrives: { [number]: boolean } = { [0] = true }
	for f, fl in floors do
		if f ~= 0 then
			for _, a in fl.area do
				if findC(node(f, a)) == findC(streetNode) then
					arrives[f] = true
					break
				end
			end
		end
	end

	state.arrives = arrives
	local stepFree: { [number]: boolean } = { [0] = true }
	state.stepFree = stepFree
	-- Andares com objeto que funciona: é neles que o elevador faz falta.
	local used: { [number]: boolean } = {}
	local issues: { Issue } = {}
	local pids = {}
	for pid, e in layout do
		if AccessNeeds.ITEMS[e.i] then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	for _, pid in pids do
		local e = layout[pid]
		local f = e.f or 0
		local fl = floors[f]
		for _, need in AccessNeeds.ITEMS[e.i] do
			local find = if need.who == "staff" then findS else findC
			local goal = find(streetNode)
			local ok, free, hit = false, false, nil :: string?
			local smooth = findF(streetNode)
			if need.side == "inside" then
				for _, c in deps.build.cells(deps.catalog.get(e.i), e.x, e.z, e.r) do
					local on = fl.blocked[key(size, c[1], c[2])]
					hit = hit or on
					ok = ok or not on
				end
			else
				for _, c in Access.sideCells(deps, e, need.side) do
					local k = key(size, c[1] + c[3], c[2] + c[4])
					local wall = wallBetween(fl, size, c[1], c[2], c[3], c[4])
					local a = fl.area[k]
					if wall or not a then
						hit = hit or wall or fl.blocked[k]
					else
						free = true
						ok = ok or find(node(f, a)) == goal
						if findF(node(f, a)) == smooth then
							stepFree[f] = true
						end
					end
				end
			end
			if not ok then
				table.insert(issues, {
					pid = pid,
					item = e.i,
					reason = if not free
						then "blocked"
						elseif not arrives[f] then "floor"
						else "path",
					role = need.role,
					stop = need.stop,
					hit = if free then nil else hit,
				})
				break -- um aviso por objeto; o próximo aparece depois deste
			elseif need.side ~= "inside" and e.i ~= "elevator" then
				used[f] = true
			end
		end
	end
	-- Um aviso por andar, na escada que chega a ele.
	for f in used do
		if not stepFree[f] and floors[f - 1] then
			local stairs = table.clone(floors[f - 1].stairs)
			table.sort(stairs)
			if stairs[1] then
				table.insert(issues, {
					pid = stairs[1],
					item = layout[stairs[1]].i,
					reason = "steps",
					role = "steps",
					stop = false,
				})
			end
		end
	end
	return issues
end

-- Atualiza o estado. Devolve true se os problemas foram recalculados.
function Access.update(
	state: State,
	layout: { [string]: any },
	deps: Deps,
	pause: (() -> ())?
): boolean
	local rest = pause or function() end
	local dirty: { [number]: boolean } = {}
	local changed = false
	local now: { [string]: string } = {}
	local top, bottom = 0, 0
	local function touch(sig: string)
		local f, kind = string.match(sig, "^(-?%d+)(%a)")
		changed = true
		if kind == "a" then -- elevador ocupa a coluna inteira
			for level = Infra.LOWEST_LEVEL, 9 do
				dirty[level] = true
			end
		elseif kind == "p" then
			dirty[tonumber(f) :: number] = true
			if f == "-1" then
				dirty[0] = true -- o vão da escada do subsolo fica no térreo
			end
		end
	end
	for pid, e in layout do
		local item = deps.catalog.get(e.i)
		if not item or item.layer == "ceiling" then
			continue
		end
		local f = e.f or 0
		top = math.max(top, f, if item.special == "stairs" then f + 1 else 0)
		bottom = math.min(bottom, f)
		-- p = muda por onde se anda; g = só pisos do térreo (importa aos carros).
		local kind = if item.special == "elevator"
			then "a"
			elseif item.layer == "floor" and f == 0 then "g"
			else "p"
		local sig = `{f}{kind}{e.i},{e.x},{e.z},{e.r}`
		now[pid] = sig
		if state.seen[pid] ~= sig then
			touch(sig)
			if state.seen[pid] then
				touch(state.seen[pid])
			end
		end
	end
	for pid, sig in state.seen do
		if not now[pid] then
			touch(sig)
		end
	end
	if not changed and state.floors[0] then
		state.rebuilt = 0
		return false
	end
	-- Copia: com `pause`, o layout vivo pode mudar no meio do cálculo.
	local frozen: { [string]: any } = {}
	for pid, e in layout do
		if now[pid] then
			frozen[pid] = table.clone(e)
		end
	end
	local rebuilt = 0
	for f = bottom, top do
		if dirty[f] or not state.floors[f] then
			state.floors[f] = buildFloor(frozen, deps, f, rest)
			rebuilt += 1
			rest()
		end
	end
	for f in table.clone(state.floors) do
		if f > top or f < bottom then
			state.floors[f] = nil
		end
	end
	local issues = evaluate(state, frozen, deps)
	rest()
	local extra: { Issue } = {}
	local spots = Parking.survey(frozen, deps.catalog, deps.build, deps.size)
	rest()
	local pids = {}
	for pid, s in spots do
		if not s.ok then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	for _, pid in pids do
		local s = spots[pid]
		table.insert(issues, {
			pid = pid,
			item = frozen[pid].i,
			reason = s.reason :: string,
			role = "vehicle",
			stop = true,
			hit = s.hit,
		})
	end
	-- Vaga em andar alto: sem escada o cliente só desce a pé pela rampa.
	for pid, s in spots do
		local e = frozen[pid]
		if s.ok and Infra.SPOTS[e.i] and (e.f or 0) ~= 0 and not state.arrives[e.f] then
			table.insert(extra, {
				pid = pid,
				item = e.i,
				reason = "floor",
				role = "vehicle",
				stop = false,
			})
		end
	end
	for pid in Parking.looseRamps(frozen, deps.catalog, deps.build, deps.size) do
		table.insert(
			extra,
			{ pid = pid, item = frozen[pid].i, reason = "ramp", role = "ramp", stop = true }
		)
	end
	table.sort(extra, function(a, b)
		return a.pid < b.pid
	end)
	for _, issue in extra do
		table.insert(issues, issue)
	end
	state.seen = now
	state.issues = issues
	state.rebuilt = rebuilt
	return true
end

-- Objetos que não podem ser usados agora.
function Access.inoperative(state: State): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, issue in state.issues do
		if issue.stop then
			out[issue.pid] = true
		end
	end
	return out
end

-- Células que o objeto precisa livres, para mostrar no terreno.
function Access.useCells(deps: Deps, e: any, role: string): { { x: number, z: number } }
	local out = {}
	local item = deps.catalog.get(e.i)
	if role == "ramp" then
		return out -- as bocas da rampa ficam em andares diferentes
	elseif role == "vehicle" then
		local _, lane = Parking.areas(item, e.x, e.z, e.r)
		for x = lane.x0, lane.x1 do
			for z = lane.z0, lane.z1 do
				table.insert(out, { x = x, z = z })
			end
		end
		return out
	end
	for _, need in AccessNeeds.ITEMS[e.i] or {} do
		if need.role == role then
			if need.side == "inside" then
				for _, c in deps.build.cells(item, e.x, e.z, e.r) do
					table.insert(out, { x = c[1], z = c[2] })
				end
			else
				for _, c in Access.sideCells(deps, e, need.side) do
					table.insert(out, { x = c[1] + c[3], z = c[2] + c[4] })
				end
			end
		end
	end
	return out
end

-- Solução sugerida: chave em Strings (diag.fix.*).
function Access.fixKey(issue: Issue): string
	if issue.role == "vehicle" or issue.role == "ramp" then
		return `diag.fix.{issue.reason}`
	elseif issue.reason == "blocked" then
		return if issue.hit then "diag.fix.blocked" else "diag.fix.edge"
	end
	return `diag.fix.{issue.reason}`
end

return Access
