--!strict
--[[
	BuildLogic: regras puras da construção em grade, com andares. Usada pelo
	servidor (que decide) e pelo cliente (só para pintar a pré-visualização de
	verde ou vermelho). O servidor sempre revalida.

	Grade do território: gridN x gridN células; célula (0, 0) no canto de
	menor X e menor Z. Andar f: 0 = térreo. Rotação r = 0..3 (quartos de
	volta); com r ímpar, largura e profundidade trocam.

	Layout salvo no território (profile.estate):
	  layout[pid] = { i = itemId, x, z, f = andar, r = rotação, t = quando }
	  seq = contador para gerar pids únicos ("p1", "p2", ...)

	Regras especiais por item (campo `special` do catálogo):
	  "stairs":   sobe do andar f para f + 1; o andar de cima precisa estar
	              liberado e as células de cima ficam sem piso (o buraco).
	  "ramp":     rampa de veículos; mesmas regras da escada.
	  "elevator": só no térreo; reserva a coluna em todos os andares.
	Nos andares acima do térreo, objetos precisam de piso embaixo.

	Módulo PURO: catálogo, posse e regras chegam no `ctx`.
]]

local BuildLogic = {}

-- c = índice da cor (Build.PALETTE), m = índice do material (Build.MATERIALS),
-- a = cor dos detalhes (Build.PALETTE; pés, molduras, bases);
-- sem c/m, o item usa a cor e o material do catálogo.
export type Entry = {
	i: string,
	x: number,
	z: number,
	f: number?,
	r: number,
	t: number,
	c: number?,
	m: number?,
	o: boolean?, -- vaga de antes da regra do asfalto (perfil v11)
	g: boolean?, -- presente (não custou dinheiro)
}

export type ItemLike = {
	id: string,
	layer: string,
	w: number,
	d: number,
	price: number,
	special: string?,
}

export type Ctx = {
	getItem: (string) -> ItemLike?,
	gridN: number,
	maxFloors: number,
	basements: number?, -- subsolos existentes no jogo (nil = nenhum)
	maxItems: number,
	-- Peso do terreno em peças 3D (Build/PartCount). Opcional: sem isso só a
	-- quantidade de itens limita.
	maxParts: number?,
	partsOf: ((itemId: string) -> number)?,
	ownsCell: (x: number, z: number) -> boolean,
	floorAllowed: (f: number) -> boolean,
	sellRefund: number,
	undoWindow: number,
	paletteSize: number,
	materialCount: number,
	-- Regra própria de alguns itens (vaga exige asfalto e manobra): devolve o
	-- motivo da recusa. Opcional; vem de fora para este módulo seguir puro.
	placeRule: ((
		layout: { [string]: Entry },
		itemId: string,
		x: number,
		z: number,
		f: number,
		r: number
	) -> PlaceError?)?,
	-- Preço que não é o do catálogo (vaga: curva dos desbloqueios, 0 se há
	-- uma guardada). nil = preço normal.
	priceOf: ((layout: { [string]: Entry }, itemId: string) -> number?)?,
}

export type PlaceError =
	"item_unknown"
	| "bad_args"
	| "out_of_bounds"
	| "not_owned"
	| "floor_locked"
	| "blocked"
	| "no_support"
	| "max_items"
	| "max_parts"
	| "insufficient_funds"
	| "supports"
	| "parking_ground"
	| "parking_maneuver"
	| "parking_obstacle"
	| "parking_buy"

local function isInt(v: any): boolean
	return type(v) == "number" and v == v and math.floor(v) == v
end

function BuildLogic.footprint(item: ItemLike, r: number): (number, number)
	if r % 2 == 1 then
		return item.d, item.w
	end
	return item.w, item.d
end

function BuildLogic.cellKey(x: number, z: number, f: number): string
	return `{x},{z},{f}`
end

-- Células (x, z) cobertas pelo item.
function BuildLogic.cells(item: ItemLike, x: number, z: number, r: number): { { number } }
	local w, d = BuildLogic.footprint(item, r)
	local list = {}
	for dx = 0, w - 1 do
		for dz = 0, d - 1 do
			table.insert(list, { x + dx, z + dz })
		end
	end
	return list
end

function BuildLogic.count(layout: { [string]: Entry }): number
	local n = 0
	for _ in layout do
		n += 1
	end
	return n
end

-- Peças 3D do terreno inteiro.
function BuildLogic.partTotal(
	layout: { [string]: Entry },
	partsOf: (itemId: string) -> number
): number
	local n = 0
	for _, e in layout do
		n += partsOf(e.i)
	end
	return n
end

-- Só as peças que encostam no retângulo de células (com 1 de folga, para as
-- paredes das bordas), de qualquer andar. Conferir um lugar não precisa do
-- terreno inteiro: com 10 mil peças, montar o mapa completo travava o jogo.
function BuildLogic.near(
	layout: { [string]: Entry },
	ctx: Ctx,
	x0: number,
	z0: number,
	x1: number,
	z1: number
): { [string]: Entry }
	local out: { [string]: Entry } = {}
	x0 -= 1
	z0 -= 1
	x1 += 1
	z1 += 1
	for pid, e in layout do
		local ex, ez = e.x, e.z
		if ex <= x1 and ez <= z1 then
			local item = ctx.getItem(e.i)
			if item then
				local w, d = item.w, item.d
				if e.r % 2 == 1 then
					w, d = d, w
				end
				if ex + w > x0 and ez + d > z0 then
					out[pid] = e
				end
			end
		end
	end
	return out
end

-- Borda da célula (x, z) onde fica uma parede com giro r. r = 0 fica no lado
-- -Z da célula (o da rua), r = 1 no +X, r = 2 no +Z, r = 3 no -X. Bordas são
-- normalizadas: a mesma borda vista das duas células tem a mesma chave, então
-- duas paredes nunca se sobrepõem e cantos se encontram sem fresta.
function BuildLogic.edgeOf(x: number, z: number, r: number): (string, number)
	if r == 0 then
		return `h{x}`, z
	elseif r == 2 then
		return `h{x}`, z + 1
	elseif r == 1 then
		return `v{x + 1}`, z
	end
	return `v{x}`, z
end

-- Borda da frente de um objeto (lado +Z do modelo, onde ficam o cliente e
-- a fila). A frente gira com o item: r = 0 olha para +Z, 1 para -X, 2 para
-- -Z, 3 para +X (mesmo sentido de BuildService.itemCFrame).
local FRONT_EDGE = { [0] = 2, [1] = 3, [2] = 0, [3] = 1 }
local FRONT_STEP = { [0] = { 0, 1 }, [1] = { -1, 0 }, [2] = { 0, -1 }, [3] = { 1, 0 } }

-- O lado de atendimento do objeto está todo fechado por paredes (porta não
-- fecha)? Usado para o caixa: cliente não paga através da parede.
function BuildLogic.frontBlocked(
	layout: { [string]: Entry },
	ctx: Ctx,
	pid: string,
	passable: (string) -> boolean,
	occ: { [string]: { [string]: string } }?
): boolean
	local entry = layout[pid]
	local item = entry and ctx.getItem(entry.i)
	if not entry or not item then
		return false
	end
	local r = entry.r % 4
	local f = entry.f or 0
	local w, d = BuildLogic.footprint(item, r)
	local x, z = entry.x, entry.z
	local edges = (occ or BuildLogic.occupancy(
		BuildLogic.near(layout, ctx, x, z, x + w - 1, z + d - 1),
		ctx
	)).edge
	local inside: { [string]: boolean } = {}
	local cells = BuildLogic.cells(item, entry.x, entry.z, r)
	for _, c in cells do
		inside[`{c[1]},{c[2]}`] = true
	end
	local step = FRONT_STEP[r]
	for _, c in cells do
		if not inside[`{c[1] + step[1]},{c[2] + step[2]}`] then
			local ex, ez = BuildLogic.edgeOf(c[1], c[2], FRONT_EDGE[r])
			local wall = edges[BuildLogic.cellKey(ex :: any, ez, f)]
			local wallEntry = wall and layout[wall]
			if not wallEntry or passable(wallEntry.i) then
				return false
			end
		end
	end
	return true
end

-- Reservas que um item faz: lista de { camada, x, z, andar }.
-- Paredes (layer "edge") reservam bordas: x vira "h<x>"/"v<x>".
function BuildLogic.claims(
	item: ItemLike,
	e: Entry,
	maxFloors: number,
	basements: number?
): { { any } }
	local f = e.f or 0
	local out = {}
	for _, c in BuildLogic.cells(item, e.x, e.z, e.r) do
		if item.special == "elevator" then
			for level = -(basements or 0), maxFloors - 1 do
				table.insert(out, { "object", c[1], c[2], level })
				if level ~= 0 then
					table.insert(out, { "floor", c[1], c[2], level })
				end
			end
		elseif item.layer == "edge" then
			local ex, ez = BuildLogic.edgeOf(c[1], c[2], e.r)
			table.insert(out, { "edge", ex, ez, f })
		else
			table.insert(out, { item.layer, c[1], c[2], f })
			if item.special == "stairs" or item.special == "ramp" then
				table.insert(out, { "floor", c[1], c[2], f + 1 })
			end
		end
	end
	return out
end

-- occ[camada][chave da célula com andar] = pid
function BuildLogic.occupancy(
	layout: { [string]: Entry },
	ctx: Ctx
): { [string]: { [string]: string } }
	local occ: { [string]: { [string]: string } } =
		{ floor = {}, object = {}, edge = {}, ceiling = {} }
	for pid, entry in layout do
		local item = ctx.getItem(entry.i)
		if item then
			for _, c in BuildLogic.claims(item, entry, ctx.maxFloors, ctx.basements) do
				local layer = occ[c[1]]
				if layer then
					layer[BuildLogic.cellKey(c[2], c[3], c[4])] = pid
				end
			end
		end
	end
	return occ
end

-- Piso de verdade (item de camada floor, não reserva de escada/elevador).
local function hasFloorTile(layout, occ, ctx, x, z, f): boolean
	local pid = occ.floor[BuildLogic.cellKey(x, z, f)]
	if not pid then
		return false
	end
	local item = ctx.getItem(layout[pid].i)
	return item ~= nil and item.layer == "floor" and item.special == nil
end

-- Quanto custa colocar mais um deste item agora.
function BuildLogic.priceFor(layout: { [string]: Entry }, ctx: Ctx, item: ItemLike): number
	local own = ctx.priceOf and ctx.priceOf(layout, item.id)
	return own or item.price
end

function BuildLogic.validatePlace(
	layout: { [string]: Entry },
	ctx: Ctx,
	itemId: any,
	x: any,
	z: any,
	f: any,
	r: any,
	cash: number
): (boolean, PlaceError?)
	local item = if type(itemId) == "string" then ctx.getItem(itemId) else nil
	if not item then
		return false, "item_unknown"
	end
	if not (isInt(x) and isInt(z) and isInt(f) and isInt(r)) or r < 0 or r > 3 then
		return false, "bad_args"
	end
	local w, d = BuildLogic.footprint(item, r)
	if x < 0 or z < 0 or x + w > ctx.gridN or z + d > ctx.gridN then
		return false, "out_of_bounds"
	end
	if not ctx.floorAllowed(f) then
		return false, "floor_locked"
	end
	if item.special == "elevator" and f ~= 0 then
		return false, "bad_args"
	end
	if (item.special == "stairs" or item.special == "ramp") and not ctx.floorAllowed(f + 1) then
		return false, "floor_locked"
	end
	local cells = BuildLogic.cells(item, x, z, r)
	for _, c in cells do
		if not ctx.ownsCell(c[1], c[2]) then
			return false, "not_owned"
		end
	end
	if BuildLogic.count(layout) >= ctx.maxItems then
		return false, "max_items"
	end
	local partsOf = ctx.partsOf
	if
		ctx.maxParts
		and partsOf
		and BuildLogic.partTotal(layout, partsOf) + partsOf(item.id) > ctx.maxParts
	then
		return false, "max_parts"
	end
	local occ = BuildLogic.occupancy(BuildLogic.near(layout, ctx, x, z, x + w - 1, z + d - 1), ctx)
	local entry: Entry = { i = item.id, x = x, z = z, f = f, r = r, t = 0 }
	for _, c in BuildLogic.claims(item, entry, ctx.maxFloors, ctx.basements) do
		local layer = occ[c[1]]
		if layer == nil or layer[BuildLogic.cellKey(c[2], c[3], c[4])] then
			return false, "blocked"
		end
	end
	-- Fora do térreo, objetos, paredes e escadas precisam de piso embaixo.
	if f ~= 0 and item.layer ~= "floor" then
		for _, c in cells do
			if not hasFloorTile(layout, occ, ctx, c[1], c[2], f) then
				return false, "no_support"
			end
		end
	end
	-- No térreo o chão é natural, menos no vão de escada ou rampa do subsolo.
	if f == 0 and item.layer ~= "floor" then
		for _, c in cells do
			local pid = occ.floor[BuildLogic.cellKey(c[1], c[2], 0)]
			if pid and not hasFloorTile(layout, occ, ctx, c[1], c[2], 0) then
				return false, "no_support"
			end
		end
	elseif f == -1 and (item.special == "stairs" or item.special == "ramp") then
		for _, c in cells do
			if occ.object[BuildLogic.cellKey(c[1], c[2], 0)] then
				return false, "blocked"
			end
		end
	end
	if ctx.placeRule then
		local why = ctx.placeRule(layout, item.id, x, z, f, r)
		if why then
			return false, why
		end
	end
	if cash < BuildLogic.priceFor(layout, ctx, item) then
		return false, "insufficient_funds"
	end
	return true, nil
end

-- Trocar paredes por uma janela/porta/vitrine direto na parede: o item novo
-- (camada "edge") pode ocupar bordas que já têm peças de parede, desde que
-- cada peça substituída caiba inteira no lugar do item novo. Devolve os pids
-- substituídos e o custo: a diferença para o que foi pago (negativo = volta
-- dinheiro). Presente e peça de teste não valem crédito.
function BuildLogic.replacePlan(
	layout: { [string]: Entry },
	ctx: Ctx,
	itemId: any,
	x: any,
	z: any,
	f: any,
	r: any,
	cash: number
): (boolean, PlaceError?, { string }?, number?)
	local item = if type(itemId) == "string" then ctx.getItem(itemId) else nil
	if not item or item.layer ~= "edge" then
		return false, "blocked", nil, nil
	end
	if not (isInt(x) and isInt(z) and isInt(f) and isInt(r)) or r < 0 or r > 3 then
		return false, "bad_args", nil, nil
	end
	local w, d = BuildLogic.footprint(item, r)
	local occ = BuildLogic.occupancy(BuildLogic.near(layout, ctx, x, z, x + w - 1, z + d - 1), ctx)
	local entry: Entry = { i = item.id, x = x, z = z, f = f, r = r, t = 0 }
	local mine: { [string]: boolean } = {}
	local hit: { [string]: boolean } = {}
	for _, c in BuildLogic.claims(item, entry, ctx.maxFloors, ctx.basements) do
		local key = BuildLogic.cellKey(c[2], c[3], c[4])
		mine[key] = true
		local pid = occ.edge[key]
		if pid then
			hit[pid] = true
		end
	end
	local pids = {}
	local credit = 0
	for pid in hit do
		local old = layout[pid]
		local oldItem = ctx.getItem(old.i)
		if not oldItem or oldItem.layer ~= "edge" or old.i == item.id then
			return false, "blocked", nil, nil -- trocar pelo mesmo item não faz sentido
		end
		for _, c in BuildLogic.claims(oldItem, old, ctx.maxFloors, ctx.basements) do
			if not mine[BuildLogic.cellKey(c[2], c[3], c[4])] then
				return false, "blocked", nil, nil -- peça maior que o vão: não corta
			end
		end
		table.insert(pids, pid)
		credit += BuildLogic.paidFor(old, oldItem)
	end
	if #pids == 0 then
		return false, "blocked", nil, nil
	end
	table.sort(pids)
	-- O resto das regras vale como se as peças antigas já tivessem saído.
	local rest = table.clone(layout)
	for _, pid in pids do
		rest[pid] = nil
	end
	local cost = item.price - credit
	local ok, err = BuildLogic.validatePlace(rest, ctx, itemId, x, z, f, r, math.huge)
	if not ok then
		return false, err, nil, nil
	end
	if cash < cost then
		return false, "insufficient_funds", pids, cost
	end
	return true, nil, pids, cost
end

-- Cor e material escolhidos são válidos? (nil = padrão do catálogo)
function BuildLogic.validStyle(c: any, m: any, ctx: Ctx): boolean
	local okC = c == nil or (isInt(c) and c >= 1 and c <= ctx.paletteSize)
	local okM = m == nil or (isInt(m) and m >= 1 and m <= ctx.materialCount)
	return okC and okM
end

-- Itens que ficariam sem apoio se este piso saísse (bloqueia a remoção).
-- `skip`: peças que não contam (saem junto).
function BuildLogic.supports(
	layout: { [string]: Entry },
	ctx: Ctx,
	pid: string,
	skip: { [string]: boolean }?
): boolean
	local entry = layout[pid]
	local item = entry and ctx.getItem(entry.i)
	if not item or item.layer ~= "floor" or (entry.f or 0) == 0 then
		return false
	end
	local f = entry.f or 0
	local mine: { [string]: boolean } = {}
	for _, c in BuildLogic.cells(item, entry.x, entry.z, entry.r) do
		mine[`{c[1]},{c[2]}`] = true
	end
	local w, d = BuildLogic.footprint(item, entry.r)
	local x1, z1 = entry.x + w - 1, entry.z + d - 1
	for otherPid, other in BuildLogic.near(layout, ctx, entry.x, entry.z, x1, z1) do
		local otherItem = ctx.getItem(other.i)
		if
			otherPid ~= pid
			and not (skip and skip[otherPid])
			and otherItem
			and (other.f or 0) == f
			and otherItem.layer ~= "floor"
			and otherItem.special ~= "elevator"
		then
			for _, c in BuildLogic.cells(otherItem, other.x, other.z, other.r) do
				if mine[`{c[1]},{c[2]}`] then
					return true
				end
			end
		end
	end
	return false
end

-- Mover um item já pago para (x, z, f, r): mesmas regras de colocar, sem
-- cobrar, ignorando o próprio item. Um piso de andar alto que segura algo em
-- cima não pode sair do lugar.
function BuildLogic.validateMove(
	layout: { [string]: Entry },
	ctx: Ctx,
	pid: any,
	x: any,
	z: any,
	f: any,
	r: any
): (boolean, PlaceError?)
	local entry = if type(pid) == "string" then layout[pid] else nil
	if not entry then
		return false, "item_unknown"
	end
	if entry.x == x and entry.z == z and (entry.f or 0) == f and entry.r == r then
		return false, "bad_args"
	end
	if BuildLogic.supports(layout, ctx, pid) then
		return false, "supports"
	end
	local others: { [string]: Entry } = {}
	for key, e in layout do
		if key ~= pid then
			others[key] = e
		end
	end
	return BuildLogic.validatePlace(others, ctx, entry.i, x, z, f, r, math.huge)
end

-- Mover um grupo junto (dx, dz em células, mesmo andar e mesma rotação).
-- Valida tudo antes de mexer: ou o grupo inteiro vai, ou nada muda. Peças
-- de fora que dependem de um piso do grupo impedem o movimento.
BuildLogic.GROUP_MAX = 60

-- Peças em volta de um grupo, no lugar de hoje e no lugar novo, com folga para
-- a manobra das vagas: cada peça do grupo confere só esta parte do terreno.
local GROUP_MARGIN = 8
local function aroundGroup(
	layout: { [string]: Entry },
	ctx: Ctx,
	pids: { string },
	dx: number,
	dz: number
): { [string]: Entry }
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, pid in pids do
		local e = layout[pid]
		local item = ctx.getItem(e.i)
		local w, d = 1, 1
		if item then
			w, d = BuildLogic.footprint(item, e.r)
		end
		x0 = math.min(x0, e.x, e.x + dx)
		z0 = math.min(z0, e.z, e.z + dz)
		x1 = math.max(x1, e.x + w, e.x + dx + w)
		z1 = math.max(z1, e.z + d, e.z + dz + d)
	end
	local m = GROUP_MARGIN
	return BuildLogic.near(layout, ctx, x0 - m, z0 - m, x1 + m, z1 + m)
end

-- Limites já conferidos para o grupo inteiro.
local function withoutLimits(ctx: Ctx): Ctx
	local free = table.clone(ctx)
	free.maxItems = math.huge
	free.maxParts = nil
	return free
end

function BuildLogic.validateMoveGroup(
	layout: { [string]: Entry },
	ctx: Ctx,
	pids: any,
	dx: any,
	dz: any
): (boolean, PlaceError?)
	if type(pids) ~= "table" or #pids < 1 or #pids > BuildLogic.GROUP_MAX then
		return false, "bad_args"
	end
	if not (isInt(dx) and isInt(dz)) or (dx == 0 and dz == 0) then
		return false, "bad_args"
	end
	local group: { [string]: boolean } = {}
	for _, pid in pids do
		if type(pid) ~= "string" or group[pid] or not layout[pid] then
			return false, "item_unknown"
		end
		group[pid] = true
	end
	local others = aroundGroup(layout, ctx, pids, dx, dz)
	for _, pid in pids do
		others[pid] = nil
	end
	local free = withoutLimits(ctx)
	-- Um piso alto do grupo segurando algo que fica: recusa.
	for _, pid in pids do
		if BuildLogic.supports(layout, ctx, pid, group) then
			return false, "supports"
		end
	end
	-- Pisos primeiro, para o que vai em cima achar apoio no lugar novo.
	local order = table.clone(pids)
	table.sort(order, function(a, b)
		local ia, ib = ctx.getItem(layout[a].i), ctx.getItem(layout[b].i)
		local fa = if ia and ia.layer == "floor" then 0 else 1
		local fb = if ib and ib.layer == "floor" then 0 else 1
		if fa ~= fb then
			return fa < fb
		end
		return a < b
	end)
	for _, pid in order do
		local e = layout[pid]
		local f = e.f or 0
		local ok, err =
			BuildLogic.validatePlace(others, free, e.i, e.x + dx, e.z + dz, f, e.r, math.huge)
		if not ok then
			return false, err
		end
		local moved = table.clone(e)
		moved.x, moved.z = e.x + dx, e.z + dz
		others[pid] = moved
	end
	return true, nil
end

-- Aplica um movimento já validado (mantém cor, material e hora da compra).
-- Copiar um grupo (fila 12): as cópias ficam deslocadas (dx, dz) e não
-- podem encostar em nada, nem no original. Tudo ou nada; devolve o custo
-- total (preço de tabela de cada item), que precisa caber em `cash`.
function BuildLogic.validateCopyGroup(
	layout: { [string]: Entry },
	ctx: Ctx,
	pids: any,
	dx: any,
	dz: any,
	cash: number
): (boolean, PlaceError?, number)
	if type(pids) ~= "table" or #pids < 1 or #pids > BuildLogic.GROUP_MAX then
		return false, "bad_args", 0
	end
	if not (isInt(dx) and isInt(dz)) or (dx == 0 and dz == 0) then
		return false, "bad_args", 0
	end
	local seen: { [string]: boolean } = {}
	for _, pid in pids do
		if type(pid) ~= "string" or seen[pid] or not layout[pid] then
			return false, "item_unknown", 0
		end
		seen[pid] = true
	end
	if BuildLogic.count(layout) + #pids > ctx.maxItems then
		return false, "max_items", 0
	end
	local partsOf = ctx.partsOf
	if ctx.maxParts and partsOf then
		local parts = BuildLogic.partTotal(layout, partsOf)
		for _, pid in pids do
			parts += partsOf(layout[pid].i)
		end
		if parts > ctx.maxParts then
			return false, "max_parts", 0
		end
	end
	local free = withoutLimits(ctx)
	local probe = aroundGroup(layout, ctx, pids, dx, dz)
	local all: { [string]: Entry } = table.clone(layout) -- o preço da vaga conta todas
	local total = 0
	for _, pid in BuildLogic.copyOrder(layout, ctx, pids) do
		local e = layout[pid]
		local item = ctx.getItem(e.i)
		if not item then
			return false, "item_unknown", 0
		end
		local ok, err =
			BuildLogic.validatePlace(probe, free, e.i, e.x + dx, e.z + dz, e.f or 0, e.r, math.huge)
		if not ok then
			return false, err, 0
		end
		-- Copiar só usa vagas guardadas: comprar é uma a uma, com o preço à
		-- vista (uma cópia sem querer poderia custar milhões).
		local own = ctx.priceOf and ctx.priceOf(all, e.i)
		if own and own > 0 then
			return false, "parking_buy", 0
		end
		total += own or item.price
		local copy = table.clone(e)
		copy.x, copy.z = e.x + dx, e.z + dz
		probe[`copy_{pid}`] = copy
		all[`copy_{pid}`] = copy
	end
	if cash < total then
		return false, "insufficient_funds", total
	end
	return true, nil, total
end

-- Ordem de colocação de um grupo: pisos primeiro (para o que vai em cima
-- achar apoio), depois por pid.
function BuildLogic.copyOrder(layout: { [string]: Entry }, ctx: Ctx, pids: { string }): { string }
	local order = table.clone(pids)
	table.sort(order, function(a, b)
		local ia, ib = ctx.getItem(layout[a].i), ctx.getItem(layout[b].i)
		local fa = if ia and ia.layer == "floor" then 0 else 1
		local fb = if ib and ib.layer == "floor" then 0 else 1
		if fa ~= fb then
			return fa < fb
		end
		return a < b
	end)
	return order
end

function BuildLogic.move(estate: any, pid: string, x: number, z: number, f: number, r: number)
	local entry = estate.layout[pid]
	entry.x, entry.z, entry.f, entry.r = x, z, f, r
	entry.o = nil -- vaga antiga perde o asfalto próprio ao sair do lugar
end

-- Grava no layout e devolve o pid novo. Chame só depois de validar e cobrar.
function BuildLogic.place(
	estate: any,
	itemId: string,
	x: number,
	z: number,
	f: number,
	r: number,
	now: number,
	c: number?,
	m: number?
): string
	estate.seq += 1
	local pid = `p{estate.seq}`
	estate.layout[pid] = { i = itemId, x = x, z = z, f = f, r = r, t = now, c = c, m = m }
	return pid
end

-- Quanto o jogador pagou por esta peça. Presente (g) e peça montada pela
-- ferramenta de teste (t = 0) não custaram nada, então nunca viram dinheiro.
function BuildLogic.paidFor(entry: Entry, item: ItemLike): number
	if entry.g or entry.t == 0 then
		return 0
	end
	return item.price
end

-- Quanto volta ao retirar a peça do mapa.
function BuildLogic.refundFor(entry: Entry, item: ItemLike, ctx: Ctx): number
	return math.floor(BuildLogic.paidFor(entry, item) * math.min(ctx.sellRefund, 1))
end

-- Centro do item em studs, relativo ao canto (0, 0) do território.
function BuildLogic.localCenter(
	item: ItemLike,
	x: number,
	z: number,
	r: number,
	cell: number
): (number, number)
	local w, d = BuildLogic.footprint(item, r)
	return (x + w / 2) * cell, (z + d / 2) * cell
end

-- Inverso: dado um ponto relativo ao canto do território, a célula de canto
-- que centraliza o item ali, presa dentro da grade.
function BuildLogic.cellAt(
	item: ItemLike,
	lx: number,
	lz: number,
	r: number,
	cell: number,
	gridN: number
): (number, number)
	local w, d = BuildLogic.footprint(item, r)
	local x = math.floor(lx / cell - w / 2 + 0.5)
	local z = math.floor(lz / cell - d / 2 + 0.5)
	return math.clamp(x, 0, gridN - w), math.clamp(z, 0, gridN - d)
end

function BuildLogic.isValidEntry(entry: any): boolean
	return type(entry) == "table"
		and type(entry.i) == "string"
		and isInt(entry.x)
		and isInt(entry.z)
		and (entry.f == nil or isInt(entry.f))
		and isInt(entry.r)
		and type(entry.t) == "number"
		and (entry.c == nil or isInt(entry.c))
		and (entry.m == nil or isInt(entry.m))
		and (entry.a == nil or isInt(entry.a))
		and (entry.o == nil or entry.o == true)
end

return BuildLogic
