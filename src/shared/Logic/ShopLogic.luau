--!strict
--[[
	ShopLogic: prateleiras, abertura da loja e simulação dos clientes (V0.3).

	Módulo PURO: recebe Config.Products (products) e Config.Store (config) por
	parâmetro e um gerador aleatório rng() -> [0, 1). Testado com Lune.

	Salvo no perfil (profile.shop):
	  shelves = { [pid] = { p = productId, u = unidades } }
	  open    = boolean
	  rating  = { avg, n }   média móvel das avaliações
	  stats   = { sales, units, customers, lost }
	  prices  = { [productId] = ajuste em % } (sem entrada = preço de referência)
	  xp, level                nível da loja

	Só em memória (por servidor): a simulação dos clientes (sim). O perfil só
	muda quando um cliente PAGA: aí as unidades saem da prateleira e o valor
	entra no caixa. Enquanto isso elas ficam apenas reservadas na simulação
	(sim.reserved), então servidor caindo ou dono saindo nunca some com nada.

	Ciclo do cliente: walkIn -> shopping -> queue -> paying -> walkOut.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local RecipeLogic = if script ~= nil
	then require(script.Parent.RecipeLogic)
	else (require :: any)("./RecipeLogic")

local ShopLogic = {}

-- Linha do cesto: de prateleira (shelf) ou de estação de receita (station,
-- montada só no pagamento, com o cardápio menu e os adicionais extras).
export type BasketLine = {
	p: string,
	u: number,
	price: number,
	shelf: string?,
	station: string?,
	menu: string?,
	flavor: string?,
	extras: { [string]: number }?,
	remove: { [string]: boolean }?,
	-- Kit (joalheria): componentes reservados, cada um em sua vitrine.
	parts: { { shelf: string, p: string, u: number } }?,
	-- Lacrado (eletrônicos): sai do depósito; o mostruário fica na mesa.
	sealed: boolean?,
}
export type Customer = {
	id: number,
	state: "walkIn"
		| "shopping"
		| "fitWait"
		| "fitting"
		| "queue"
		| "paying"
		| "dining"
		| "walkOut",
	t: number,
	wants: { string },
	basket: { BasketLine },
	missing: number,
	waited: number,
	expensive: number,
	stars: number?,
	lane: number?,
	-- Caixa em cuja fila o cliente entrou (fila por caixa, teste de 30 min).
	qlane: number?,
	hold: boolean?,
	holdTag: any?, -- marca da espera atual (ShopService)
	seat: string?, -- mesa onde está comendo (restaurante)
	toGo: boolean?, -- copo descartável: não suja a mesa
	cabin: string?, -- provador em uso (moda)
	fitWaited: number?,
	kind: string?, -- perfil do visitante (ShopLogic.visitorKind)
	patience: number?, -- multiplica Store.QUEUE_PATIENCE
	missedId: string?, -- primeiro produto procurado e não achado
	born: number?, -- sim.clock na chegada (mede o tempo até a fila)
}
export type Sim = {
	-- Só no Modo de teste (medição de desempenho): teto de clientes e
	-- multiplicador de chegadas. Fora dele ficam nil e valem as regras normais.
	crowdCap: number?,
	-- Limite pelas vagas operantes (SpotLogic.capacity); crowdCap (Modo de
	-- teste) vale antes dele.
	spotCap: number?,
	crowdBoost: number?,
	attended: { [string]: boolean }?, -- balcões com atendente no lugar
	hot: { string }?, -- produtos em alta no evento
	customers: { Customer },
	queue: { number },
	lanes: { [number]: number },
	reserved: { [string]: number },
	seq: number,
	acc: number,
	-- Tempo de atendimento medido no caixa (do chamado até pagar, com a
	-- caminhada do boneco até o balcão): média móvel, em segundos.
	clock: number?,
	serviceAvg: number?,
	-- Tempo medido da entrada até a fila (escolhendo), média móvel.
	shopAvg: number?,
	-- Último portão da entrada e quantos compradores contavam contra ele
	-- (diagnóstico de tela: EmpireLanes).
	gateNow: { gate: number, pipeline: number }?,
	-- O mesmo por caixa: o balcão do restaurante (prato preparado) é bem mais
	-- lento que o do supermercado e não pode baixar a fila dos outros.
	laneAvg: { [number]: number }?,
	payStart: { [number]: number }?,
	-- Restaurante: lugares ocupados e mesas sujas (só nesta sessão).
	seated: { [string]: number }?,
	dirty: { [string]: boolean }?,
	-- Moda: provador -> cliente que está nele.
	cabins: { [string]: number }?,
	-- Procuras sem estoque no expositor (produto -> clientes), só nesta sessão.
	demand: { [string]: number }?,
	-- Eletrônicos: unidades lacradas do depósito reservadas por produto.
	depot: { [string]: number }?,
	-- Divulgação (campanhas e sinalização): multiplica as chegadas.
	boost: number?,
	-- Saídas sem compra por motivo desde a última leitura do gerente.
	exits: { [string]: number }?,
}
export type Event = {
	lane: number?,
	kind: "arrive"
		| "shop"
		| "queue"
		| "pay"
		| "sale"
		| "abandon"
		| "leave"
		| "dine"
		| "dirty"
		| "fit"
		| "fitDone",
	cabin: string?,
	returned: number?,
	table: string?,
	id: number,
	amount: number?,
	units: number?,
	cups: { string }?, -- copos montados (RecipeLogic.code), para o desenho
	stars: number?,
	shelves: { string }?,
	byProduct: { [string]: number }?,
	costs: { [string]: number }?, -- custo de tabela do vendido, por produto
	-- Saída sem compra: motivo verificável (missing, browse, queueFull,
	-- slowQueue, noCheckout, noCabin, blocked) e produto que faltou.
	cause: string?,
	product: string?,
}

-- ----------------------------------------------------------------- planta

local function sortedPids(layout: { [string]: any }): { string }
	local pids = {}
	for pid in layout do
		table.insert(pids, pid)
	end
	table.sort(pids)
	return pids
end

-- Expositores da planta: lista ordenada de { pid, kind, units }.
-- Andares que clientes e funcionários alcançam a pé: o térreo e cada andar
-- com uma escada saindo do andar de baixo (que também precisa ser alcançável).
ShopLogic.sortedPids = sortedPids

function ShopLogic.reachableFloors(layout: { [string]: any }, config: any): { [number]: boolean }
	local stairsFrom: { [number]: boolean } = {}
	for _, entry in layout do
		if type(entry) == "table" and config.STAIRS and config.STAIRS[entry.i] then
			stairsFrom[entry.f or 0] = true
		end
	end
	local ok: { [number]: boolean } = { [0] = true }
	local f = 0
	while stairsFrom[f] do
		f += 1
		ok[f] = true
	end
	return ok
end

-- Gôndola com seções (fila 16): um expositor com `sections` > 1 vira várias
-- prateleiras lógicas "pid-s1", "pid-s2"..., cada uma com o seu produto e
-- units / sections de espaço. O pid do item continua um só na planta.
function ShopLogic.sectionPid(pid: string, k: number): string
	return `{pid}-s{k}`
end

-- Pid do item na planta e número da seção (nil se não for seção).
function ShopLogic.splitPid(pid: string): (string, number?)
	local base, k = string.match(pid, "^(.+)%-s(%d+)$")
	if base then
		return base, tonumber(k)
	end
	return pid, nil
end

local function entryOf(layout: { [string]: any }, pid: string): any
	local direct = layout[pid]
	if direct ~= nil then
		return direct
	end
	local base = ShopLogic.splitPid(pid)
	return layout[base]
end
ShopLogic.entryOf = entryOf

-- Espaço de um expositor (ou de uma seção): { kind, units } ou nil.
function ShopLogic.displayOf(layout: { [string]: any }, pid: string, config: any): any?
	local base, k = ShopLogic.splitPid(pid)
	local entry = layout[pid] or layout[base]
	local d = type(entry) == "table" and config.DISPLAYS[entry.i]
	if not d then
		return nil
	end
	local sections = d.sections or 1
	if layout[pid] ~= nil then
		-- pid do próprio item: só é expositor se não tiver seções.
		return if sections > 1 then nil else d
	end
	if sections <= 1 or not k or k < 1 or k > sections then
		return nil
	end
	return { kind = d.kind, units = d.units // sections }
end

function ShopLogic.displays(
	layout: { [string]: any },
	config: any
): { { pid: string, kind: string, units: number } }
	local out = {}
	local reach = ShopLogic.reachableFloors(layout, config)
	for _, pid in sortedPids(layout) do
		local entry = layout[pid]
		local d = type(entry) == "table" and config.DISPLAYS[entry.i]
		if d and reach[entry.f or 0] then
			local sections = d.sections or 1
			if sections > 1 then
				for k = 1, sections do
					table.insert(out, {
						pid = ShopLogic.sectionPid(pid, k),
						kind = d.kind,
						units = d.units // sections,
					})
				end
			else
				table.insert(out, { pid = pid, kind = d.kind, units = d.units })
			end
		end
	end
	return out
end

-- Estações de receita alcançáveis (açaí): pid e cardápio.
function ShopLogic.stations(
	layout: { [string]: any },
	config: any
): { { pid: string, menu: string } }
	local out = {}
	if not config.STATIONS then
		return out
	end
	local reach = ShopLogic.reachableFloors(layout, config)
	for _, pid in sortedPids(layout) do
		local entry = layout[pid]
		local st = type(entry) == "table" and config.STATIONS[entry.i]
		if st and reach[entry.f or 0] then
			table.insert(out, { pid = pid, menu = st.menu })
		end
	end
	return out
end

local function stationOf(layout: { [string]: any }, pid: string, config: any): any?
	local entry = layout[pid]
	if type(entry) ~= "table" or not config.STATIONS then
		return nil
	end
	return config.STATIONS[entry.i]
end
ShopLogic.stationOf = stationOf

-- Cardápio da estação (personalização no balcão): o jogador desliga
-- tamanhos ou adicionais; clientes só pedem o que está ligado.
-- Salvo em shop.menuOff[pid] = { [id] = true }.
function ShopLogic.menuOn(shop: any, pid: string, id: string): boolean
	local off = shop.menuOff and shop.menuOff[pid]
	return not (off and off[id])
end

export type MenuError = "not_station" | "unknown_item" | "last_size" | "last_flavor"

function ShopLogic.setMenu(
	shop: any,
	layout: { [string]: any },
	pid: string,
	id: string,
	on: boolean,
	config: any
): (boolean, MenuError?)
	local st = stationOf(layout, pid, config)
	local menu = st and RecipeLogic.MENUS[st.menu]
	if not menu then
		return false, "not_station"
	end
	local isSize = false
	for _, size in menu.sizes do
		if size.id == id then
			isSize = true
		end
	end
	local isFlavor = menu.flavors ~= nil and table.find(menu.flavors, id) ~= nil
	if not isSize and not isFlavor and menu.extras[id] == nil then
		return false, "unknown_item"
	end
	if not on and isSize then
		-- Pelo menos um tamanho fica ligado.
		local left = 0
		for _, size in menu.sizes do
			if size.id ~= id and ShopLogic.menuOn(shop, pid, size.id) then
				left += 1
			end
		end
		if left == 0 then
			return false, "last_size"
		end
	end
	if not on and isFlavor then
		-- E pelo menos um sabor.
		local left = 0
		for _, flavor in menu.flavors do
			if flavor ~= id and ShopLogic.menuOn(shop, pid, flavor) then
				left += 1
			end
		end
		if left == 0 then
			return false, "last_flavor"
		end
	end
	shop.menuOff = shop.menuOff or {}
	local off = shop.menuOff[pid] or {}
	off[id] = if on then nil else true
	shop.menuOff[pid] = if next(off) then off else nil
	return true, nil
end

-- Confere o formato salvo do cardápio.
function ShopLogic.isMenuValid(menuOff: any): boolean
	if menuOff == nil then
		return true
	end
	if type(menuOff) ~= "table" then
		return false
	end
	for pid, off in menuOff do
		if type(pid) ~= "string" or type(off) ~= "table" then
			return false
		end
		local n = 0
		for id, v in off do
			n += 1
			if type(id) ~= "string" or v ~= true or n > 32 then
				return false
			end
		end
	end
	return true
end

-- Sabores ligados que ainda dão um copo deste tamanho. Cardápio sem sabores: nil.
function ShopLogic.flavorsFor(shop: any, pid: string, menu: any, sizeId: string): { string }?
	if not menu.flavors then
		return nil
	end
	local out = {}
	local stock = shop.station and shop.station[pid]
	for _, flavor in menu.flavors do
		if
			stock
			and ShopLogic.menuOn(shop, pid, flavor)
			and RecipeLogic.check(stock, menu, { size = sizeId, flavor = flavor })
		then
			table.insert(out, flavor)
		end
	end
	return out
end

-- Copos que a estação ainda monta, por tamanho do cardápio (ordem do cardápio).
function ShopLogic.servable(shop: any, pid: string, menuId: string): { { id: string, n: number } }
	local out = {}
	local menu = RecipeLogic.MENUS[menuId]
	local stock = shop.station and shop.station[pid]
	if not menu then
		return out
	end
	for _, size in menu.sizes do
		local n = 0
		if stock and menu.flavors then
			-- O sabor ligado que mais rende.
			for _, flavor in menu.flavors do
				if ShopLogic.menuOn(shop, pid, flavor) then
					n = math.max(n, RecipeLogic.servings(stock, menu, size.id, flavor))
				end
			end
		elseif stock then
			n = RecipeLogic.servings(stock, menu, size.id)
		end
		table.insert(out, { id = size.id, n = n })
	end
	return out
end

-- Põe unidades de um ingrediente na estação (só unidades inteiras que cabem).
-- Devolve quantas unidades entraram.
function ShopLogic.stationAdd(
	shop: any,
	layout: { [string]: any },
	pid: string,
	product: any,
	units: number,
	config: any
): (number, StockError?)
	local st = stationOf(layout, pid, config)
	local ing = product and product.ingredient
	local menu = st and RecipeLogic.MENUS[st.menu]
	if not st or not menu then
		return 0, "not_display"
	end
	if not ing or menu.cost[ing.key] == nil then
		return 0, "wrong_display"
	end
	local cap = config.STATION_CAP[ing.key] or 0
	shop.station = shop.station or {}
	local stock = shop.station[pid] or {}
	local cur = stock[ing.key] or 0
	local fit = math.min(units, (cap - cur) // ing.per)
	if fit <= 0 then
		return 0, "full"
	end
	stock[ing.key] = cur + fit * ing.per
	shop.station[pid] = stock
	return fit, nil
end

-- Ingrediente que a estação mais precisa e que há no depósito (repositor).
local function stationNeed(
	shop: any,
	pid: string,
	menuId: string,
	products: any,
	config: any
): (string?, number)
	local menu = RecipeLogic.MENUS[menuId]
	if not menu then
		return nil, math.huge
	end
	local stock = shop.station and shop.station[pid] or {}
	local partial = shop.partial or {}
	local keys = {}
	for k in menu.cost do
		table.insert(keys, k)
	end
	table.sort(keys)
	-- Base e copos antes de sabores e complementos: sem eles nada sai.
	local essential: { [string]: boolean } = {}
	for _, size in menu.sizes do
		essential[size.cup] = true
		for k in size.base do
			essential[k] = true
		end
	end
	local best, bestFill, bestScore = nil, math.huge, math.huge
	for _, k in keys do
		local product = products.ingredientFor(k) :: any
		local cap = config.STATION_CAP[k] or 0
		if product and cap > 0 then
			local have = (shop.stock[product.id] or 0) + (partial[product.id] or 0)
			local room = (cap - (stock[k] or 0)) // product.ingredient.per
			local fill = (stock[k] or 0) / cap
			-- Viagem vale a pena com meia caixa, ou com metade do pote quando ele
			-- é menor que a caixa (antes a granola nunca era reposta).
			local worth = math.min(
				math.ceil(product.unitsPerBox / 2),
				math.ceil(cap / product.ingredient.per / 2)
			)
			local score = fill + (if essential[k] then 0 else 0.3)
			if have > 0 and room >= worth and score < bestScore then
				best, bestFill, bestScore = product.id, fill, score
			end
		end
	end
	return best, bestFill
end

function ShopLogic.checkouts(layout: { [string]: any }, config: any): number
	local n = 0
	for _, entry in layout do
		if type(entry) == "table" and config.CHECKOUTS[entry.i] then
			n += 1
		end
	end
	return n
end

-- Autoatendimento primeiro, depois os caixas com gente, cada grupo na ordem
-- recebida: as pistas que funcionam ficam sempre contíguas (1..serving).
-- Devolve também quantas são de autoatendimento.
function ShopLogic.orderLanes(
	pids: { string },
	layout: { [string]: any },
	config: any
): ({ string }, number)
	local own = config.SELF_CHECKOUTS or {}
	local out, rest = {}, {}
	for _, pid in pids do
		table.insert(if own[layout[pid].i] then out else rest, pid)
	end
	local selfLanes = #out
	table.move(rest, 1, #rest, selfLanes + 1, out)
	return out, selfLanes
end

-- Pistas na ordem da simulação.
function ShopLogic.lanePids(layout: { [string]: any }, config: any): ({ string }, number)
	local pids = {}
	for _, pid in sortedPids(layout) do
		local entry = layout[pid]
		if type(entry) == "table" and config.CHECKOUTS[entry.i] then
			table.insert(pids, pid)
		end
	end
	return ShopLogic.orderLanes(pids, layout, config)
end

-- A pista atende esta compra? spec nil = caixa com funcionário: atende tudo.
function ShopLogic.laneTakes(spec: any, basket: { any }, products: any): boolean
	if not spec then
		return true
	end
	local units = 0
	for _, line in basket do
		local product = products.get(line.p)
		local made = line.station ~= nil
			or (product ~= nil and (product.prep == true or product.dine == true))
		if spec.goods == "food" then
			if not made then
				return false
			end
		elseif made or line.sealed or line.parts then
			-- Feito na hora, lacrado e kit dependem de alguém entregar.
			return false
		end
		units += line.u
	end
	return units <= spec.units
end

-- Andar de cada caixa, na ordem dos caixas (a mesma que o serviço usa para
-- os pontos). Restaurante no 3º piso: quem comprou lá paga
-- no caixa de lá, não desce ao supermercado.
function ShopLogic.laneFloors(layout: { [string]: any }, config: any): { number }
	local out = {}
	for _, pid in ShopLogic.lanePids(layout, config) do
		table.insert(out, layout[pid].f or 0)
	end
	return out
end

-- Andar onde o cliente pegou o último item (prateleira ou estação).
function ShopLogic.shoppedFloor(c: any, layout: { [string]: any }): number?
	for k = #c.basket, 1, -1 do
		local line = c.basket[k]
		local pid = line.shelf
			or line.station
			or (line.parts and line.parts[1] and line.parts[1].shelf)
		if type(pid) == "string" then
			local entry = layout[(ShopLogic.splitPid(pid))]
			if type(entry) == "table" then
				return entry.f or 0
			end
		end
	end
	return nil
end

function ShopLogic.hasDoor(layout: { [string]: any }, config: any): boolean
	for _, entry in layout do
		if type(entry) == "table" and config.DOORS[entry.i] then
			return true
		end
	end
	return false
end

function ShopLogic.accepts(kind: string, product: any, config: any): boolean
	local accepts = config.ACCEPTS[kind]
	return accepts ~= nil and accepts[product.display] == true
end

-- Produto fixado pelo dono num expositor (nil = livre: qualquer produto aceito).
function ShopLogic.assigned(shop: any, pid: string): string?
	local assign = shop.assign
	return if type(assign) == "table" then assign[pid] else nil
end

-- Fixa (ou libera, com nil) o produto de um expositor. Só produtos aceitos
-- pelo tipo do expositor. Mercadoria já exposta de outro produto continua lá
-- até acabar; ninguém repõe o produto antigo.
function ShopLogic.assign(
	shop: any,
	layout: { [string]: any },
	pid: string,
	productId: string?,
	products: any,
	config: any
): (boolean, StockError?)
	local display = ShopLogic.displayOf(layout, pid, config)
	if not display then
		return false, "not_display"
	end
	if productId ~= nil then
		local product = products.get(productId)
		if not product then
			return false, "unknown_product"
		end
		if not ShopLogic.accepts(display.kind, product, config) then
			return false, "wrong_display"
		end
	end
	shop.assign = shop.assign or {}
	shop.assign[pid] = productId
	return true, nil
end

-- Remove dados de prateleiras que não existem mais na planta (vendidas/movidas
-- continuam: o pid é o mesmo). Unidades de prateleira vendida voltam ao estoque
-- em caixas inteiras; sobra de caixa aberta se perde (como na vida real).
function ShopLogic.reconcile(shop: any, layout: { [string]: any }, products: any, config: any)
	for pid, s in shop.shelves do
		if not ShopLogic.displayOf(layout, pid, config) then
			local product = products.get(s.p)
			if product and s.u > 0 then
				local boxes = s.u // product.unitsPerBox
				if boxes > 0 then
					shop.stock[s.p] = (shop.stock[s.p] or 0) + boxes
				end
				-- O resto volta como caixa aberta (nada some).
				local rest = s.u - boxes * product.unitsPerBox
				if rest > 0 then
					shop.partial = shop.partial or {}
					shop.partial[s.p] = (shop.partial[s.p] or 0) + rest
					if shop.partial[s.p] >= product.unitsPerBox then
						shop.partial[s.p] -= product.unitsPerBox
						shop.stock[s.p] = (shop.stock[s.p] or 0) + 1
					end
				end
			end
			shop.shelves[pid] = nil
		end
	end
	-- Estação vendida: ingredientes voltam ao depósito em unidades inteiras
	-- (sobra de ml/g que não fecha uma unidade se perde).
	if type(shop.station) == "table" then
		for pid, stock in shop.station do
			if not stationOf(layout, pid, config) then
				for key, q in stock do
					local product = products.ingredientFor(key) :: any
					if product and q > 0 then
						local units = q // product.ingredient.per
						local boxes = units // product.unitsPerBox
						if boxes > 0 then
							shop.stock[product.id] = (shop.stock[product.id] or 0) + boxes
						end
						local rest = units - boxes * product.unitsPerBox
						if rest > 0 then
							shop.partial = shop.partial or {}
							shop.partial[product.id] = (shop.partial[product.id] or 0) + rest
							if shop.partial[product.id] >= product.unitsPerBox then
								shop.partial[product.id] -= product.unitsPerBox
								shop.stock[product.id] = (shop.stock[product.id] or 0) + 1
							end
						end
					end
				end
				shop.station[pid] = nil
			end
		end
	end
	-- Produto fixado num expositor que não existe mais: some junto.
	if type(shop.assign) == "table" then
		for pid in shop.assign do
			if not ShopLogic.displayOf(layout, pid, config) then
				shop.assign[pid] = nil
			end
		end
	end
end

export type Requirements = { door: boolean, checkout: boolean, stocked: boolean }

function ShopLogic.requirements(
	shop: any,
	layout: { [string]: any },
	config: any
): (boolean, Requirements)
	local stocked = false
	for pid, s in shop.shelves do
		if s.u > 0 and entryOf(layout, pid) ~= nil then
			stocked = true
			break
		end
	end
	if not stocked then
		for _, st in ShopLogic.stations(layout, config) do
			for _, s in ShopLogic.servable(shop, st.pid, st.menu) do
				if s.n > 0 then
					stocked = true
				end
			end
		end
	end
	local req = {
		door = ShopLogic.hasDoor(layout, config),
		checkout = ShopLogic.checkouts(layout, config) > 0,
		stocked = stocked,
	}
	return req.door and req.checkout and req.stocked, req
end

-- ----------------------------------------------------------------- reposição

export type StockError =
	"not_display"
	| "wrong_display"
	| "other_product"
	| "no_stock"
	| "full"
	| "unknown_product"
	| "assigned_other"

-- Leva caixas inteiras do depósito para um expositor. Devolve unidades postas.
function ShopLogic.stockShelf(
	shop: any,
	layout: { [string]: any },
	pid: string,
	productId: string,
	products: any,
	config: any,
	maxBoxes: number?
): (boolean, StockError?, number)
	local display = ShopLogic.displayOf(layout, pid, config)
	if not display then
		return false, "not_display", 0
	end
	local product = products.get(productId)
	if not product then
		return false, "unknown_product", 0
	end
	if not ShopLogic.accepts(display.kind, product, config) then
		return false, "wrong_display", 0
	end
	local shelf = shop.shelves[pid]
	if shelf and shelf.u > 0 and shelf.p ~= productId then
		return false, "other_product", 0
	end
	local boxesInStock = shop.stock[productId] or 0
	if boxesInStock <= 0 then
		return false, "no_stock", 0
	end
	local current = if shelf and shelf.p == productId then shelf.u else 0
	local free = display.units - current
	local boxes = math.min(boxesInStock, free // product.unitsPerBox, maxBoxes or math.huge)
	if boxes <= 0 then
		return false, "full", 0
	end
	local units = boxes * product.unitsPerBox
	shop.stock[productId] = boxesInStock - boxes
	if shop.stock[productId] == 0 then
		shop.stock[productId] = nil
	end
	shop.shelves[pid] = { p = productId, u = current + units }
	return true, nil, units
end

-- Repõe com a caixa da mão (shop.hand): mesmo produto ou expositor vazio.
-- Devolve unidades postas; a caixa vazia some, sobras ficam na mão.
function ShopLogic.fillFromHand(
	shop: any,
	layout: { [string]: any },
	pid: string,
	products: any,
	config: any
): (boolean, StockError?, number)
	local hand = shop.hand
	if not hand then
		return false, "no_stock", 0
	end
	if stationOf(layout, pid, config) then
		local used, err =
			ShopLogic.stationAdd(shop, layout, pid, products.get(hand.p), hand.u, config)
		if used <= 0 then
			return false, err, 0
		end
		hand.u -= used
		if hand.u <= 0 then
			shop.hand = nil
		end
		return true, nil, used
	end
	local display = ShopLogic.displayOf(layout, pid, config)
	if not display then
		return false, "not_display", 0
	end
	local product = products.get(hand.p)
	if not product then
		return false, "unknown_product", 0
	end
	if not ShopLogic.accepts(display.kind, product, config) then
		return false, "wrong_display", 0
	end
	local fixed = ShopLogic.assigned(shop, pid)
	if fixed and fixed ~= hand.p then
		return false, "assigned_other", 0
	end
	local shelf = shop.shelves[pid]
	if shelf and shelf.u > 0 and shelf.p ~= hand.p then
		return false, "other_product", 0
	end
	local current = if shelf and shelf.p == hand.p then shelf.u else 0
	local units = math.min(hand.u, display.units - current)
	if units <= 0 then
		return false, "full", 0
	end
	shop.shelves[pid] = { p = hand.p, u = current + units }
	hand.u -= units
	if hand.u <= 0 then
		shop.hand = nil
	end
	return true, nil, units
end

-- Funcionário repositor: leva UMA caixa do depósito (a aberta primeiro) ao
-- expositor mais vazio que tenha espaço para pelo menos meia caixa. O que
-- sobrar volta para o depósito como caixa aberta. Devolve pid e produto.
-- Escolhe expositor e produto para a próxima reposição, sem mexer em nada
-- (o repositor anda até lá antes de a mercadoria mudar de lugar).
function ShopLogic.restockPlan(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any,
	reserved: { [string]: boolean }?,
	demand: { [string]: number }?,
	keep: { [string]: number }?
): (string?, string?, number)
	-- keep: produtos que ordens abertas esperam (peças da oficina): ficam no
	-- depósito, não vão para o expositor de venda.
	-- reserved: expositores que outro repositor já está abastecendo (13.2/12.8:
	-- cada transferência reserva o destino). demand: clientes que não acharam
	-- o produto; entre expositores igualmente vazios, vai primeiro o procurado.
	local partial = shop.partial or {}
	local function have(id: string): number
		if keep and (keep[id] or 0) > 0 then
			return 0
		end
		return (shop.stock[id] or 0) + (if (partial[id] or 0) > 0 then 1 else 0)
	end
	local bestPid, bestProduct, bestFill = nil, nil, math.huge
	for _, d in ShopLogic.displays(layout, config) do
		local shelf = shop.shelves[d.pid]
		local productId: string? = nil
		local fixed = ShopLogic.assigned(shop, d.pid)
		if fixed then
			-- Fixado: só repõe o produto escolhido, e só depois que o antigo acabar.
			if not (shelf and shelf.u > 0 and shelf.p ~= fixed) then
				productId = fixed
			end
		elseif shelf and (shelf.u > 0 or have(shelf.p) > 0) then
			productId = shelf.p
		else
			local most = 0
			local ids = {}
			for id in shop.stock do
				table.insert(ids, id)
			end
			for id in partial do
				if not shop.stock[id] then
					table.insert(ids, id)
				end
			end
			table.sort(ids)
			for _, id in ids do
				local p = products.get(id)
				-- Expositor vazio: primeiro o que clientes procuraram, depois o de mais caixas.
				local score = if have(id) > 0
					then have(id) + (if demand then (demand[id] or 0) * 1000 else 0)
					else 0
				if p and score > most and ShopLogic.accepts(d.kind, p, config) then
					productId, most = id, score
				end
			end
		end
		local product = productId and products.get(productId)
		if reserved and reserved[d.pid] then
			product = nil
		end
		if product and have(productId :: string) > 0 then
			local current = if shelf and shelf.p == productId then shelf.u else 0
			local wanted = if demand then math.min(demand[productId :: string] or 0, 5) else 0
			local fill = current / d.units - wanted * 0.01
			if d.units - current >= math.ceil(product.unitsPerBox / 2) and fill < bestFill then
				bestPid, bestProduct, bestFill = d.pid, productId, fill
			end
		end
	end
	for _, st in ShopLogic.stations(layout, config) do
		local productId, fill = stationNeed(shop, st.pid, st.menu, products, config)
		if productId and fill < bestFill and not (reserved and reserved[st.pid]) then
			bestPid, bestProduct, bestFill = st.pid, productId, fill
		end
	end
	return bestPid, bestProduct, bestFill
end

-- Põe uma caixa (a aberta primeiro) no expositor escolhido. Valida de novo:
-- entre o plano e a chegada do repositor o estado pode ter mudado.
function ShopLogic.restockApply(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any,
	pid: string,
	productId: string
): boolean
	local entry = entryOf(layout, pid)
	if stationOf(layout, pid, config) then
		local product = products.get(productId)
		if not product or not product.ingredient then
			return false
		end
		local partial = shop.partial or {}
		local fromPartial = (partial[productId] or 0) > 0
		local units = if fromPartial then partial[productId] else product.unitsPerBox
		if not fromPartial and (shop.stock[productId] or 0) <= 0 then
			return false
		end
		local used = ShopLogic.stationAdd(shop, layout, pid, product, units, config)
		if used <= 0 then
			return false
		end
		if fromPartial then
			partial[productId] = nil
		else
			shop.stock[productId] -= 1
			if shop.stock[productId] <= 0 then
				shop.stock[productId] = nil
			end
		end
		if units - used > 0 then
			shop.partial = partial
			partial[productId] = (partial[productId] or 0) + units - used
		end
		return true
	end
	local display = entry and ShopLogic.displayOf(layout, pid, config)
	local product = products.get(productId)
	if not display or not product or not ShopLogic.accepts(display.kind, product, config) then
		return false
	end
	local fixed = ShopLogic.assigned(shop, pid)
	if fixed and fixed ~= productId then
		return false
	end
	local partial = shop.partial or {}
	local boxes = (shop.stock[productId] or 0) + (if (partial[productId] or 0) > 0 then 1 else 0)
	if boxes <= 0 then
		return false
	end
	local shelf = shop.shelves[pid]
	if shelf and shelf.u > 0 and shelf.p ~= productId then
		return false
	end
	local current = if shelf and shelf.p == productId then shelf.u else 0
	local capacity = display.units
	if capacity - current < math.ceil(product.unitsPerBox / 2) then
		return false
	end
	local units
	if (partial[productId] or 0) > 0 then
		units = partial[productId]
		partial[productId] = nil
	else
		shop.stock[productId] = (shop.stock[productId] or 0) - 1
		if shop.stock[productId] <= 0 then
			shop.stock[productId] = nil
		end
		units = product.unitsPerBox
	end
	local put = math.min(units, capacity - current)
	shop.shelves[pid] = { p = productId, u = current + put }
	if units - put > 0 then
		shop.partial = partial
		partial[productId] = (partial[productId] or 0) + units - put
	end
	return true
end

function ShopLogic.restockOne(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any
): (string?, string?)
	local pid, productId = ShopLogic.restockPlan(shop, layout, products, config)
	if
		pid
		and productId
		and ShopLogic.restockApply(shop, layout, products, config, pid, productId)
	then
		return pid, productId
	end
	return nil, nil
end

-- Repõe tudo: cada expositor completa o próprio produto; vazio recebe o
-- produto compatível com mais caixas no depósito. Devolve unidades postas.
function ShopLogic.restockAll(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any
): number
	local total = 0
	for _, d in ShopLogic.displays(layout, config) do
		local shelf = shop.shelves[d.pid]
		local fixed = ShopLogic.assigned(shop, d.pid)
		local productId: string? = if shelf and shelf.u > 0 then shelf.p else fixed
		if fixed and productId ~= fixed then
			productId = nil
		elseif not productId then
			local best, bestBoxes = nil, 0
			local ids = {}
			for id in shop.stock do
				table.insert(ids, id)
			end
			table.sort(ids)
			for _, id in ids do
				local product = products.get(id)
				local boxes = shop.stock[id] or 0
				if product and boxes > bestBoxes and ShopLogic.accepts(d.kind, product, config) then
					best, bestBoxes = id, boxes
				end
			end
			productId = best
		end
		if productId then
			local ok, _, units =
				ShopLogic.stockShelf(shop, layout, d.pid, productId, products, config)
			if ok then
				total += units
			end
		end
	end
	return total
end

-- ----------------------------------------------------------------- preço e nível

-- A tabela legada no perfil permanece por compatibilidade; nunca altera vendas.
function ShopLogic.pricePct(_shop: any, _productId: string): number
	return 0
end

-- Preço de venda de uma unidade (inteiro, nunca abaixo de $1).
function ShopLogic.unitPrice(_shop: any, product: any): number
	return product.refPrice
end

function ShopLogic.validPrice(pct: any, config: any): boolean
	return type(pct) == "number"
		and pct == pct
		and pct >= config.PRICE_MIN_PCT
		and pct <= config.PRICE_MAX_PCT
		and pct % config.PRICE_STEP_PCT == 0
end

-- Clientes antigos ou alterados não conseguem mudar a tabela do servidor.
function ShopLogic.setPrice(
	_shop: any,
	_productId: string,
	_pct: number,
	_products: any,
	_config: any
): boolean
	return false
end

-- Chance de o cliente levar um produto pelo preço praticado.
function ShopLogic.buyChance(pct: number, config: any): number
	if pct <= 0 then
		return 1
	end
	return math.max(config.MIN_BUY_CHANCE, 1 - pct * config.PRICE_SENSITIVITY / 100)
end

-- Funcionário em tarefa desiste? Só se parou de avançar (caminho bloqueado),
-- se o boneco parou de andar sem chegar, ou no limite de segurança. Caminho
-- longo com progresso nunca é abandonado no meio.
ShopLogic.STAFF_STALL_TIMEOUT = 20
ShopLogic.STAFF_JOB_LIMIT = 240
function ShopLogic.staffGiveUp(
	stalledSeconds: number,
	elapsedSeconds: number,
	walking: boolean
): boolean
	return not walking
		or stalledSeconds > ShopLogic.STAFF_STALL_TIMEOUT
		or elapsedSeconds > ShopLogic.STAFF_JOB_LIMIT
end

-- Nível da empresa (shop.level), o que o jogador vê no HUD. Todo desbloqueio
-- por nível (produtos, veículos, campanhas) usa este valor; o antigo
-- profile.progression.level nunca subia e travava tudo no nível 1.
function ShopLogic.levelOf(profile: any): number
	local shop = profile and profile.shop
	return if shop and type(shop.level) == "number" then shop.level else 1
end

-- XP necessário para sair do nível n (GDD: 100 * n^1,6).
function ShopLogic.xpForLevel(n: number): number
	return math.floor(100 * n ^ 1.6)
end

-- Soma XP e sobe de nível. Devolve quantos níveis subiu.
function ShopLogic.addXp(shop: any, amount: number, config: any): number
	shop.xp += amount
	local ups = 0
	while shop.level < config.MAX_LEVEL and shop.xp >= ShopLogic.xpForLevel(shop.level) do
		shop.xp -= ShopLogic.xpForLevel(shop.level)
		shop.level += 1
		ups += 1
	end
	return ups
end

-- Desconto médio dos produtos expostos (0 se não houver desconto).
local function averageDiscount(shop: any): number
	local total, n = 0, 0
	local seen = {}
	for _, s in shop.shelves do
		if s.u > 0 and not seen[s.p] then
			seen[s.p] = true
			total += ShopLogic.pricePct(shop, s.p)
			n += 1
		end
	end
	if n == 0 then
		return 0
	end
	return math.max(0, -total / n)
end

-- ----------------------------------------------------------------- custos e validade

-- Custo por minuto com a loja aberta.
function ShopLogic.openCostPerMinute(layout: { [string]: any }, config: any): number
	-- Conta peças, não seções: gôndola larga paga como um expositor.
	local seen: { [string]: boolean } = {}
	local n = 0
	for _, d in ShopLogic.displays(layout, config) do
		local base = ShopLogic.splitPid(d.pid)
		if not seen[base] then
			seen[base] = true
			n += 1
		end
	end
	return config.OPEN_COST_BASE_PER_MIN + n * config.OPEN_COST_PER_DISPLAY_PER_MIN
end

-- O mesmo custo de funcionamento dividido por negócio (Finanças). Cada peça
-- paga a sua parte para o negócio do produto exposto nela (ou, vazia, do
-- tipo de expositor: arara = moda, fogão = restaurante...); a base vai para
-- o negócio principal. A soma é sempre openCostPerMinute.
function ShopLogic.openCostByBusiness(
	layout: { [string]: any },
	config: any,
	shop: any,
	products: any
): { [string]: number }
	local out: { [string]: number } = {}
	local main = products.BUSINESS_ID
	out[main] = config.OPEN_COST_BASE_PER_MIN
	local seen: { [string]: boolean } = {}
	local kinds = config.KIND_BUSINESS or {}
	for _, d in ShopLogic.displays(layout, config) do
		local base = ShopLogic.splitPid(d.pid)
		if not seen[base] then
			seen[base] = true
			local shelf = shop and shop.shelves and shop.shelves[d.pid]
			local who = if shelf and shelf.p
				then products.businessOf(shelf.p)
				else kinds[d.kind] or main
			out[who] = (out[who] or 0) + config.OPEN_COST_PER_DISPLAY_PER_MIN
		end
	end
	return out
end

-- Hortifrúti exposto estraga aos poucos. Devolve { { p, lost } }.
-- s.t marca o início da contagem (definido na primeira verificação).
function ShopLogic.spoil(
	shop: any,
	now: number,
	products: any,
	config: any
): { { p: string, lost: number } }
	local out = {}
	for _, s in shop.shelves do
		local product = products.get(s.p)
		local minutes = product and product.perishMinutes
		if minutes and s.u > 0 then
			if type(s.t) ~= "number" then
				s.t = now
			elseif now - s.t >= minutes * 60 then
				local lost = math.max(1, math.ceil(s.u * config.PERISH_FRACTION))
				s.u -= lost
				s.t = now
				table.insert(out, { p = s.p, lost = lost })
			end
		elseif s.t ~= nil and s.u == 0 then
			s.t = nil
		end
	end
	return out
end

-- ----------------------------------------------------------------- clientes

function ShopLogic.newSim(): Sim
	return {
		customers = {},
		queue = {},
		lanes = {},
		reserved = {},
		seq = 0,
		acc = 0,
		seated = {},
		dirty = {},
	}
end

-- Produtos diferentes expostos agora (com unidades).
function ShopLogic.variety(shop: any): number
	local seen, n = {}, 0
	for _, s in shop.shelves do
		if s.u > 0 and not seen[s.p] then
			seen[s.p] = true
			n += 1
		end
	end
	return n
end

function ShopLogic.arrivalsPerMinute(shop: any, config: any): number
	local base = config.BASE_ARRIVALS_PER_MIN
		+ config.ARRIVALS_PER_PRODUCT * ShopLogic.variety(shop)
	local r = shop.rating
	local factor = if r.n > 0 then 0.6 + 0.12 * r.avg else 1
	local level = (shop.level or 1) - 1
	local bonus = 1
		+ level * config.ARRIVALS_PER_LEVEL
		+ averageDiscount(shop) * config.DISCOUNT_ARRIVAL_BONUS / 100
	return math.min(config.MAX_ARRIVALS_PER_MIN, base * factor * bonus)
end

function ShopLogic.addRating(shop: any, stars: number, config: any)
	local r = shop.rating
	r.n = math.min(r.n + 1, config.RATING_WINDOW)
	r.avg += (stars - r.avg) / r.n
end

-- O cliente procura, em geral, o que a loja expõe (com centenas de SKUs no
-- catálogo, sortear de tudo faria quase todo pedido falhar). Uma parte
-- (WANT_UNSTOCKED_CHANCE) procura algo que não está exposto: é o "faltou".
local function pickWants(
	shop: any,
	layout: { [string]: any },
	products: any,
	rng: () -> number,
	config: any,
	hot: { string }? -- em alta no evento: o dobro da procura, se exposto
): { string }
	local list = products.LIST
	local offered = {}
	local seen = {}
	for _, pid in sortedPids(shop.shelves) do
		local sh = shop.shelves[pid]
		if sh.u > 0 and not seen[sh.p] then
			seen[sh.p] = true
			table.insert(offered, sh.p)
			if hot and table.find(hot, sh.p) then
				table.insert(offered, sh.p)
			end
		end
	end
	-- Kits (joalheria) com todos os componentes expostos.
	for _, kit in products.KITS or {} do
		local all = true
		for id in kit.kit do
			if not seen[id] then
				all = false
			end
		end
		if all then
			table.insert(offered, kit.id)
		end
	end
	-- Copos que alguma estação ainda monta entram no cardápio do dia.
	for _, st in ShopLogic.stations(layout, config) do
		for _, s in ShopLogic.servable(shop, st.pid, st.menu) do
			if s.n > 0 and not seen[s.id] and ShopLogic.menuOn(shop, st.pid, s.id) then
				seen[s.id] = true
				table.insert(offered, s.id)
			end
		end
	end
	local miss = config.WANT_UNSTOCKED_CHANCE or 0.15
	local n = 1 + math.floor(rng() * config.MAX_WANTS)
	local wants = {}
	for _ = 1, n do
		if #offered > 0 and rng() >= miss then
			table.insert(wants, offered[1 + math.floor(rng() * #offered)])
		else
			table.insert(wants, list[1 + math.floor(rng() * #list)].id)
		end
	end
	return wants
end

local function available(sim: Sim, shop: any, pid: string): number
	local s = shop.shelves[pid]
	return if s then s.u - (sim.reserved[pid] or 0) else 0
end

local function findShelf(sim: Sim, shop: any, layout: { [string]: any }, productId: string): string?
	local best: string? = nil
	for pid, s in shop.shelves do
		if s.p == productId and entryOf(layout, pid) ~= nil and available(sim, shop, pid) > 0 then
			if best == nil or pid < best then
				best = pid
			end
		end
	end
	return best
end

-- Unidades lacradas livres no depósito (caixas fechadas + aberta − reservas).
local function depotFree(sim: Sim, shop: any, productId: string, products: any): number
	local p = products.get(productId)
	if not p then
		return 0
	end
	local partial = shop.partial or {}
	local total = (shop.stock[productId] or 0) * p.unitsPerBox + (partial[productId] or 0)
	return total - ((sim.depot or {})[productId] or 0)
end

-- Tira n unidades do depósito (caixa aberta primeiro). Atômico.
local function takeFromDepot(shop: any, productId: string, n: number, products: any): boolean
	local p = products.get(productId)
	if not p then
		return false
	end
	shop.partial = shop.partial or {}
	local partial = shop.partial
	if (shop.stock[productId] or 0) * p.unitsPerBox + (partial[productId] or 0) < n then
		return false
	end
	while n > 0 do
		local open = partial[productId] or 0
		if open <= 0 then
			shop.stock[productId] -= 1
			if shop.stock[productId] <= 0 then
				shop.stock[productId] = nil
			end
			open = p.unitsPerBox
		end
		local used = math.min(open, n)
		open -= used
		n -= used
		partial[productId] = if open > 0 then open else nil
	end
	return true
end

-- Mesa de demonstração com o aparelho exposto (o de menor pid).
local function findDemo(shop: any, layout: { [string]: any }, productId: string): string?
	local best: string? = nil
	for pid, s in shop.shelves do
		if s.p == productId and s.u > 0 and entryOf(layout, pid) ~= nil then
			if best == nil or pid < best then
				best = pid
			end
		end
	end
	return best
end

-- Compra de lacrado: uma unidade do depósito e, às vezes, acessórios.
local function reserveSealed(
	sim: Sim,
	shop: any,
	c: Customer,
	product: any,
	products: any,
	rng: () -> number,
	config: any
): boolean
	if depotFree(sim, shop, product.id, products) < 1 then
		return false
	end
	sim.depot = sim.depot or {}
	local depot = sim.depot :: { [string]: number }
	depot[product.id] = (depot[product.id] or 0) + 1
	table.insert(c.basket, { p = product.id, u = 1, price = product.refPrice, sealed = true })
	for _, addonId in product.addons or {} do
		local addon = products.get(addonId)
		if
			addon
			and rng() < (config.ADDON_CHANCE or 0)
			and depotFree(sim, shop, addonId, products) >= 1
		then
			depot[addonId] = (depot[addonId] or 0) + 1
			table.insert(c.basket, { p = addonId, u = 1, price = addon.refPrice, sealed = true })
		end
	end
	return true
end

-- Kit: reserva todos os componentes ou nenhum (cada um na vitrine de
-- menor pid com unidades livres). Devolve as vitrines visitadas.
local function reserveKit(
	sim: Sim,
	shop: any,
	layout: { [string]: any },
	c: Customer,
	product: any
): { string }?
	local ids = {}
	for id in product.kit do
		table.insert(ids, id)
	end
	table.sort(ids)
	local plan = {}
	for _, id in ids do
		local n = product.kit[id]
		local best: string? = nil
		for pid, s in shop.shelves do
			if s.p == id and entryOf(layout, pid) ~= nil and available(sim, shop, pid) >= n then
				if best == nil or pid < best then
					best = pid
				end
			end
		end
		if not best then
			return nil
		end
		table.insert(plan, { shelf = best, p = id, u = n })
	end
	local shelves = {}
	for _, part in plan do
		sim.reserved[part.shelf] = (sim.reserved[part.shelf] or 0) + part.u
		table.insert(shelves, part.shelf)
	end
	table.insert(c.basket, { p = product.id, u = 1, price = product.refPrice, parts = plan })
	return shelves
end

local function take(
	sim: Sim,
	shop: any,
	c: Customer,
	pid: string,
	products: any,
	rng: () -> number,
	config: any
)
	local s = shop.shelves[pid]
	local want = config.MIN_UNITS + math.floor(rng() * (config.MAX_UNITS - config.MIN_UNITS + 1))
	local product = products.get(s.p)
	-- `most`: embalagem grande (balde de festa) sai uma por cliente.
	local u = math.min(want, product.most or want, available(sim, shop, pid))
	sim.reserved[pid] = (sim.reserved[pid] or 0) + u
	table.insert(
		c.basket,
		{ p = s.p, u = u, price = ShopLogic.unitPrice(shop, product), shelf = pid }
	)
end

-- Estação que ainda monta o copo pedido (a de menor pid).
local function findStation(
	shop: any,
	layout: { [string]: any },
	sizeId: string,
	config: any
): { pid: string, menu: string }?
	for _, st in ShopLogic.stations(layout, config) do
		for _, s in ShopLogic.servable(shop, st.pid, st.menu) do
			if s.id == sizeId and s.n > 0 and ShopLogic.menuOn(shop, st.pid, sizeId) then
				return st
			end
		end
	end
	return nil
end

-- Com atendente: às vezes o cliente aceita o próximo produto mais caro que o
-- balcão monta (o copo maior, o especial).
local function upgrade(
	shop: any,
	st: { pid: string, menu: string },
	sizeId: string,
	rng: () -> number,
	config: any
): string
	if rng() >= (config.ATTENDANT_UPGRADE or 0) then
		return sizeId
	end
	local prices: { [string]: number } = {}
	for _, s in (RecipeLogic.MENUS[st.menu] :: any).sizes do
		prices[s.id] = s.price
	end
	local best, bestPrice = sizeId, math.huge
	for _, s in ShopLogic.servable(shop, st.pid, st.menu) do
		local price = prices[s.id]
		if
			s.n > 0
			and price > prices[sizeId]
			and price < bestPrice
			and ShopLogic.menuOn(shop, st.pid, s.id)
		then
			best, bestPrice = s.id, price
		end
	end
	return best
end

-- Pedido por receita: um copo, com sabor quando o cardápio tem, e às vezes
-- com complementos (20 g de cada). O cliente só pede o que a estação tem. O
-- estoque só baixa no pagamento (montagem atômica).
local function orderRecipe(
	shop: any,
	c: Customer,
	st: { pid: string, menu: string },
	sizeId: string,
	rng: () -> number,
	config: any,
	attended: boolean?
)
	local menu = RecipeLogic.MENUS[st.menu] :: any
	local stock = shop.station[st.pid]
	local order: any = { size = sizeId }
	local flavors = ShopLogic.flavorsFor(shop, st.pid, menu, sizeId)
	if flavors and #flavors > 0 then
		order.flavor = flavors[1 + math.floor(rng() * #flavors) % #flavors]
	end
	local grams = RecipeLogic.EXTRA_GRAMS
	local keys = {}
	for k in menu.extras do
		if ShopLogic.menuOn(shop, st.pid, k) and (stock[k] or 0) >= grams then
			table.insert(keys, k)
		end
	end
	table.sort(keys)
	for n = 1, menu.extraPicks or 1 do
		local chance = if n == 1 then config.RECIPE_EXTRA_CHANCE else config.RECIPE_MORE_CHANCE
		local bonus = if attended then config.ATTENDANT_EXTRA or 0 else 0
		if #keys == 0 or rng() >= (chance or 0) + bonus then
			break
		end
		local extras = table.clone(order.extras or {})
		extras[table.remove(keys, 1 + math.floor(rng() * #keys) % #keys) :: string] = grams
		local try = { size = sizeId, flavor = order.flavor, extras = extras }
		if not RecipeLogic.check(stock, menu, try) then
			break -- passou do limite do copo, ou a base usa o mesmo pote
		end
		order.extras = extras
	end
	for _, s in menu.sizes do
		-- "Sem tomate", "sem calda": só ingrediente removível da receita.
		if s.id == sizeId and menu.removable and rng() < (config.RECIPE_REMOVE_CHANCE or 0) then
			local out = {}
			for k in s.base do
				if menu.removable[k] then
					table.insert(out, k)
				end
			end
			table.sort(out)
			if #out > 0 then
				order.remove = { [out[1 + math.floor(rng() * #out)]] = true }
			end
		end
	end
	table.insert(c.basket, {
		p = sizeId,
		u = 1,
		price = RecipeLogic.price(menu, order),
		station = st.pid,
		menu = st.menu,
		flavor = order.flavor,
		extras = order.extras,
		remove = order.remove,
	})
end

-- Montagem atômica na estação; sem ingrediente, oferece o pedido mais parecido
-- que ainda dá. Devolve o resultado (nil = faltou), o tamanho e o pedido que saiu.
function ShopLogic.assembleLine(shop: any, line: any): (any?, string, any?)
	local stock = shop.station and shop.station[line.station]
	local menu = RecipeLogic.MENUS[line.menu or ""]
	if not stock or not menu then
		return nil, line.p
	end
	local order = {
		size = line.p,
		flavor = line.flavor,
		extras = line.extras,
		remove = line.remove,
	}
	local res = RecipeLogic.assemble(stock, menu, order)
	if res then
		return res, line.p, order
	end
	local other = RecipeLogic.substitute(stock, menu, order, function(id)
		return ShopLogic.menuOn(shop, line.station, id)
	end)
	if other then
		return RecipeLogic.assemble(stock, menu, other), other.size, other
	end
	return nil, line.p
end

-- Drive-thru: tudo o que as estações montam agora, com o cardápio ligado.
function ShopLogic.recipeChoices(
	shop: any,
	layout: { [string]: any },
	config: any
): { { st: any, size: string } }
	local out, seen = {}, {}
	for _, st in ShopLogic.stations(layout, config) do
		for _, s in ShopLogic.servable(shop, st.pid, st.menu) do
			if s.n > 0 and not seen[s.id] and ShopLogic.menuOn(shop, st.pid, s.id) then
				seen[s.id] = true
				table.insert(out, { st = st, size = s.id })
			end
		end
	end
	return out
end

-- Pedido sorteado entre eles, com sabor e complementos como no balcão.
function ShopLogic.recipeOrder(
	shop: any,
	choices: { { st: any, size: string } },
	rng: () -> number,
	config: any
): any?
	if #choices == 0 then
		return nil
	end
	local pick = choices[1 + math.floor(rng() * #choices) % #choices]
	local holder: any = { basket = {} }
	orderRecipe(shop, holder, pick.st, pick.size, rng, config)
	return holder.basket[1]
end

local function release(sim: Sim, c: Customer)
	for _, line in c.basket do
		local shelf = line.shelf
		if shelf then
			local r = (sim.reserved[shelf] or 0) - line.u
			sim.reserved[shelf] = if r > 0 then r else nil
		end
		for _, part in line.parts or {} do
			local r = (sim.reserved[part.shelf] or 0) - part.u
			sim.reserved[part.shelf] = if r > 0 then r else nil
		end
		if line.sealed and sim.depot then
			local r = (sim.depot[line.p] or 0) - line.u
			sim.depot[line.p] = if r > 0 then r else nil
		end
	end
end

-- Desistência: a reserva acaba e as unidades continuam na prateleira.
local function putBack(sim: Sim, c: Customer)
	release(sim, c)
	c.basket = {}
end

-- Pagamento: só agora as unidades saem da prateleira (do perfil). Se a
-- prateleira sumiu ou mudou no meio, cobra só o que de fato existia.
local function checkout(
	sim: Sim,
	shop: any,
	c: Customer,
	products: any
): (number, number, { [string]: number }, { [string]: number }, {
	[string]: number,
}, { string })
	release(sim, c)
	local units, amount = 0, 0
	-- Unidades por produto (vendas recentes no fornecedor).
	local unitsSold: { [string]: number } = {}
	local function note(id: string, n: number)
		unitsSold[id] = (unitsSold[id] or 0) + n
	end
	-- Valor por produto: o serviço separa o relatório de cada negócio
	-- (varejo, cafeteria...) no mesmo saldo.
	local byProduct: { [string]: number } = {}
	-- Custo da mercadoria vendida por produto, pelo preço de tabela do
	-- fornecedor (Finanças: lucro sobre o vendido).
	local costByProduct: { [string]: number } = {}
	local function cost(id: string, value: number)
		costByProduct[id] = (costByProduct[id] or 0) + value
	end
	local cups: { string } = {}
	for _, line in c.basket do
		local s = if line.shelf then shop.shelves[line.shelf] else nil
		if line.sealed then
			-- Lacrado: sai do depósito; o aparelho da mesa não muda.
			if takeFromDepot(shop, line.p, line.u, products) then
				units += line.u
				note(line.p, line.u)
				amount += line.u * line.price
				byProduct[line.p] = (byProduct[line.p] or 0) + line.u * line.price
				cost(line.p, line.u * ShopLogic.unitCost(line.p, products))
			else
				c.missing += 1
			end
		elseif line.parts then
			-- Kit: confere todos os componentes e baixa cada um uma única vez.
			local ok = true
			for _, part in line.parts do
				local ps = shop.shelves[part.shelf]
				if not (ps and ps.p == part.p and ps.u >= part.u) then
					ok = false
				end
			end
			if ok then
				for _, part in line.parts do
					shop.shelves[part.shelf].u -= part.u
					note(part.p, part.u)
					cost(line.p, part.u * ShopLogic.unitCost(part.p, products))
				end
				units += 1
				amount += line.price
				byProduct[line.p] = (byProduct[line.p] or 0) + line.price
			else
				c.missing += 1
			end
		elseif line.station then
			-- Sem nada que dê para montar, o pedido conta como "faltou".
			local res, sold, made = ShopLogic.assembleLine(shop, line)
			if res then
				units += 1
				amount += res.price
				byProduct[sold] = (byProduct[sold] or 0) + res.price
				cost(sold, res.cost or 0)
				if made and line.menu == "acai" then
					table.insert(cups, RecipeLogic.code(made))
				end
			else
				c.missing += 1
			end
		elseif s and s.p == line.p then
			local u = math.min(line.u, s.u)
			s.u -= u
			units += u
			note(line.p, u)
			amount += u * line.price
			byProduct[line.p] = (byProduct[line.p] or 0) + u * line.price
			cost(line.p, u * ShopLogic.unitCost(line.p, products))
		end
	end
	c.basket = {}
	return units, amount, byProduct, unitsSold, costByProduct, cups
end

-- Custo de uma unidade pelo preço de tabela do fornecedor (caixa ÷ unidades).
-- Receita (estação) e serviço não têm caixa: 0 aqui, o custo vem da receita.
function ShopLogic.unitCost(id: string, products: any): number
	local p = products.get(id)
	if not p or (p.unitsPerBox or 0) <= 0 then
		return 0
	end
	return (p.boxCost or 0) / p.unitsPerBox
end

local function basketUnits(c: Customer): (number, number)
	local units, amount = 0, 0
	for _, line in c.basket do
		units += line.u
		amount += line.u * line.price
	end
	return units, amount
end

local function starsFor(c: Customer, config: any): number
	local stars = 5 - math.min(c.missing, 2)
	if c.expensive > 0 then
		stars -= 1
	end
	if c.waited > config.SLOW_QUEUE_SECONDS then
		stars -= 1
	end
	return math.max(1, stars)
end

local function findCustomer(sim: Sim, id: number): Customer?
	for _, c in sim.customers do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- Caixa com a menor fila (quem paga conta como um na frente).
-- selfLanes: as primeiras são de autoatendimento, que perdem no empate (o
-- funcionário livre é mais rápido).
function ShopLogic.shortestLane(
	sim: Sim,
	lanes: number,
	allowed: ((number) -> boolean)?,
	selfLanes: number?
): number
	local load = table.create(lanes, 0)
	for lane = 1, lanes do
		load[lane] = (if sim.lanes[lane] ~= nil then 1 else 0)
			+ (if lane <= (selfLanes or 0) then 0.5 else 0)
	end
	for _, qid in sim.queue do
		local qc = findCustomer(sim, qid)
		local l = qc and qc.qlane
		if l and load[l] then
			load[l] += 1
		end
	end
	local best: number? = nil
	for lane = 1, lanes do
		if (not allowed or allowed(lane)) and (best == nil or load[lane] < load[best]) then
			best = lane
		end
	end
	if best == nil then
		-- Nenhum caixa no andar: qualquer um serve.
		return ShopLogic.shortestLane(sim, lanes)
	end
	return best
end

-- Lugar de cada um na fila: caixa e posição atrás de quem paga (1 = próximo).
function ShopLogic.queueSlots(sim: Sim): { [number]: { lane: number, behind: number } }
	local out = {}
	local count: { [number]: number } = {}
	for _, qid in sim.queue do
		local qc = findCustomer(sim, qid)
		local lane = (qc and qc.qlane) or 1
		count[lane] = (count[lane] or 0) + 1
		out[qid] = { lane = lane, behind = count[lane] }
	end
	return out
end

local function removeFromQueue(sim: Sim, id: number)
	local i = table.find(sim.queue, id)
	if i then
		table.remove(sim.queue, i)
	end
end

-- O cliente não conseguiu chegar ao balcão (caminho bloqueado, tempo
-- esgotado): desiste sem pagar. As unidades reservadas voltam ao expositor
-- e o caixa fica livre. Devolve o evento de abandono para o serviço aplicar.
-- Perfil do visitante (13.5), fixo pelo id (não gasta sorteio): quem só
-- olha, retirada rápida, cliente habitual ou quem vem com lista. Pesos em
-- config.VISITORS; sem a tabela, todos vêm com lista.
function ShopLogic.visitorKind(id: number, config: any): string
	local weights = config.VISITORS
	if not weights then
		return "list"
	end
	local total = 0
	for _, entry in weights do
		total += entry.weight
	end
	local roll = (id * 7919 + 13) % total
	for _, entry in weights do
		if roll < entry.weight then
			return entry.kind
		end
		roll -= entry.weight
	end
	return "list"
end

-- Registra a saída sem compra e devolve o evento com o motivo.
local function abandon(sim: Sim, c: Customer, stars: number, cause: string): Event
	local exits = sim.exits or {}
	exits[cause] = (exits[cause] or 0) + 1
	sim.exits = exits
	return {
		kind = "abandon",
		id = c.id,
		stars = stars,
		cause = cause,
		product = if cause == "missing" then c.missedId else nil,
	}
end

-- cause: motivo técnico (NavLogic.TECHNICAL), padrão "blocked".
function ShopLogic.giveUp(sim: Sim, id: number, config: any, cause: string?): Event?
	for _, c in sim.customers do
		if
			c.id == id
			and (
				c.state == "paying"
				or c.state == "queue"
				or c.state == "shopping"
				or c.state == "fitWait"
				or c.state == "fitting"
			)
		then
			if c.state == "paying" and c.lane and sim.lanes[c.lane] == id then
				sim.lanes[c.lane] = nil
			end
			if sim.payStart then
				sim.payStart[id] = nil
			end
			if c.cabin and sim.cabins then
				sim.cabins[c.cabin] = nil
				c.cabin = nil
			end
			removeFromQueue(sim, id)
			putBack(sim, c)
			c.state, c.t, c.stars = "walkOut", config.WALK_OUT, 1
			c.hold, c.holdTag = nil, nil
			return abandon(sim, c, 1, cause or "blocked")
		end
	end
	return nil
end

-- Provadores na planta (moda).
local function cabinsOf(layout: { [string]: any }, config: any): { [string]: boolean }
	local out = {}
	if not config.FITTING then
		return out
	end
	for pid, entry in layout do
		if type(entry) == "table" and config.FITTING[entry.i] then
			out[pid] = true
		end
	end
	return out
end

-- Tira uma unidade de um expositor, sem mexer no que está reservado para quem
-- já pegou. Devolve preço e custo (nil = nada livre).
function ShopLogic.takeUnit(
	sim: Sim,
	shop: any,
	layout: { [string]: any },
	id: string,
	products: any,
	config: any
): (number?, number?)
	local product = products.get(id)
	for _, d in ShopLogic.displays(layout, config) do
		local shelf = shop.shelves[d.pid]
		if product and shelf and shelf.p == id and available(sim, shop, d.pid) >= 1 then
			shelf.u -= 1
			return ShopLogic.unitPrice(shop, product), ShopLogic.unitCost(id, products)
		end
	end
	return nil, nil
end

-- Um cliente novo entra na loja. Devolve o número dele.
local function enter(
	sim: Sim,
	shop: any,
	layout: { [string]: any },
	products: any,
	rng: () -> number,
	config: any,
	as: string?
): number
	sim.seq += 1
	local kind = as or ShopLogic.visitorKind(sim.seq, config)
	local wants: { string } = pickWants(shop, layout, products, rng, config, sim.hot)
	if kind == "browse" then
		wants = {} -- só olha: compra só se algo chamar a atenção
	elseif kind == "quick" then
		wants = { wants[1] } -- retirada rápida: um item, pouca paciência
	end
	table.insert(sim.customers, {
		id = sim.seq,
		state = "walkIn",
		t = config.WALK_IN,
		wants = wants,
		basket = {},
		missing = 0,
		waited = 0,
		expensive = 0,
		kind = kind,
		patience = if kind == "quick" then 0.5 elseif kind == "regular" then 1.5 else 1,
		born = sim.clock,
	})
	return sim.seq
end

-- Quem já está no terreno (motorista do posto) quer entrar: compra rápida, com
-- o mesmo teto de clientes e o mesmo portão de fila. nil = não cabe agora.
function ShopLogic.guest(
	sim: Sim,
	shop: any,
	layout: { [string]: any },
	products: any,
	rng: () -> number,
	config: any
): number?
	local door = sim.gateNow
	if
		not shop.open
		or not door
		or door.pipeline >= door.gate
		or #sim.customers >= (sim.crowdCap or sim.spotCap or config.MAX_CUSTOMERS)
	then
		return nil
	end
	door.pipeline += 1
	return enter(sim, shop, layout, products, rng, config, "quick")
end

-- Avança a simulação dt segundos. Devolve eventos para o servidor aplicar
-- (venda -> livro-caixa; abandono/venda -> nota). Não mexe em dinheiro.
function ShopLogic.step(
	sim: Sim,
	shop: any,
	layout: { [string]: any },
	dt: number,
	rng: () -> number,
	products: any,
	config: any,
	staffedLanes: number?
): { Event }
	local events: { Event } = {}
	sim.clock = (sim.clock or 0) + dt
	-- Clientes só usam o que alcançam a pé (andar sem escada fica de fora).
	local reach = ShopLogic.reachableFloors(layout, config)
	local cut = false
	for _, entry in layout do
		if type(entry) == "table" and not reach[entry.f or 0] then
			cut = true
			break
		end
	end
	if cut then
		local walkable = {}
		for pid, entry in layout do
			if type(entry) == "table" and reach[entry.f or 0] then
				walkable[pid] = entry
			end
		end
		layout = walkable
	end

	-- Fila: cabe gente em todos os caixas; atendimento só nos que têm alguém.
	local lanes = ShopLogic.checkouts(layout, config)
	local laneFloors = ShopLogic.laneFloors(layout, config)
	local lanePids, selfLanes = ShopLogic.lanePids(layout, config)
	local serving = if staffedLanes
		then selfLanes + math.min(lanes - selfLanes, staffedLanes)
		else lanes
	local laneSpecs: { [number]: any } = {}
	for lane = 1, selfLanes do
		laneSpecs[lane] = config.SELF_CHECKOUTS[layout[lanePids[lane]].i]
	end
	-- Pista (1..serving) que atende a compra, de preferência no andar dela. Sem
	-- nenhuma, espera no primeiro caixa sem funcionário (o dono pode assumir).
	local function laneFor(c: Customer): number?
		local floor = ShopLogic.shoppedFloor(c, layout)
		local takes, near = false, false
		for lane = 1, serving do
			if ShopLogic.laneTakes(laneSpecs[lane], c.basket, products) then
				takes = true
				near = near or laneFloors[lane] == floor
			end
		end
		if not takes then
			return if lanes > serving then serving + 1 else nil
		end
		return ShopLogic.shortestLane(sim, serving, function(lane: number): boolean
			return (floor == nil or not near or laneFloors[lane] == floor)
				and ShopLogic.laneTakes(laneSpecs[lane], c.basket, products)
		end, selfLanes)
	end

	-- Chegadas (só com a loja aberta e dentro do limite). Teste de 30 min do
	-- shopping: 71% das desistências eram "fila cheia" de quem entrou, comprou
	-- e não coube. Com as filas quase cheias ninguém novo entra (quem não
	-- cabe nem chega); a multidão que já está dentro continua.
	-- Compradores a caminho do caixa (na fila ou ainda escolhendo) contra o
	-- que os caixas atendem: fila cheia mais os que chegam enquanto ela anda.
	-- Teste de tela (cd96aa0): o balcão levava ~15 s por cliente (a simulação
	-- supunha ~6 s) e uma fila de 5 passava da paciência: "fila lenta" virou
	-- o maior motivo. A fila de cada caixa agora é a que anda dentro da
	-- paciência no ritmo MEDIDO do balcão.
	-- Teste de tela adf62c0: com uma média só, o restaurante (balcão lento)
	-- puxava a fila de todos para 1 por caixa e o shopping ficou com 12
	-- clientes. Agora cada caixa conta pelo próprio ritmo.
	local share = config.QUEUE_WAIT_SHARE
	local function laneCap(lane: number): number
		local avg = sim.laneAvg and sim.laneAvg[lane]
		if not (share and avg and avg > 0) then
			return config.QUEUE_PER_CHECKOUT
		end
		return math.clamp(
			math.floor(config.QUEUE_PATIENCE * share / avg),
			1,
			config.QUEUE_PER_CHECKOUT
		)
	end
	local gate = 0
	for lane = 1, math.max(1, serving) do
		gate += laneCap(lane)
	end
	gate *= config.ENTRY_GATE or 1
	-- Quem ainda escolhe nas prateleiras chega ao caixa aos poucos: com o
	-- portão contando todos como fila, os caixas ficavam ociosos (manhã: 4
	-- caixas, 464 compras em 30 min; adf62c0: 6 caixas, ~160). Folga de metade
	-- do que os caixas escoam enquanto um comprador escolhe, sem passar do
	-- portão de fila cheia (todos os caixas com a fila inteira).
	if share and sim.shopAvg and sim.serviceAvg and sim.serviceAvg > 0 then
		local full = math.max(1, serving) * config.QUEUE_PER_CHECKOUT * (config.ENTRY_GATE or 1)
		gate = math.max(
			gate,
			math.min(full, gate + math.max(1, serving) * sim.shopAvg / sim.serviceAvg * 0.5)
		)
	end
	local pipeline = #sim.queue
	for _, c in sim.customers do
		local st = c.state
		if
			(st == "walkIn" or st == "shopping" or st == "fitWait" or st == "fitting")
			and (#c.wants > 0 or #c.basket > 0)
		then
			pipeline += 1
		end
	end
	sim.gateNow = { gate = gate, pipeline = pipeline }
	if shop.open then
		sim.acc += ShopLogic.arrivalsPerMinute(shop, config) * (sim.boost or 1) * (sim.crowdBoost or 1) / 60 * dt
		while
			sim.acc >= 1
			and #sim.customers < (sim.crowdCap or sim.spotCap or config.MAX_CUSTOMERS)
			and (lanes == 0 or pipeline < gate)
		do
			sim.acc -= 1
			pipeline += 1
			local id = enter(sim, shop, layout, products, rng, config)
			table.insert(events, { kind = "arrive", id = id })
		end
		sim.acc = math.min(sim.acc, 1)
	else
		sim.acc = 0
	end

	-- Provador removido no modo construção: quem estava nele sai de lá.
	if sim.cabins then
		local present = cabinsOf(layout, config)
		for pid in sim.cabins do
			if not present[pid] then
				sim.cabins[pid] = nil
			end
		end
	end

	-- Depois das compras (e do provador): fila do caixa ou desistência.
	local function toCheckout(c: Customer)
		if #c.basket == 0 then
			-- Quem só olhava e não achou nada que quisesse não reclama.
			local browsing = c.kind == "browse" and c.missing == 0
			c.stars = if browsing then 4 else math.max(1, 3 - c.missing)
			c.state, c.t = "walkOut", config.WALK_OUT
			table.insert(
				events,
				abandon(sim, c, c.stars :: number, if c.missing > 0 then "missing" else "browse")
			)
		elseif lanes == 0 or #sim.queue >= lanes * config.QUEUE_PER_CHECKOUT then
			putBack(sim, c)
			c.state, c.t, c.stars = "walkOut", config.WALK_OUT, 1
			table.insert(
				events,
				abandon(sim, c, 1, if lanes == 0 then "noCheckout" else "queueFull")
			)
		else
			local lane = laneFor(c)
			if not lane then
				-- Só há autoatendimento e ele não aceita esta compra.
				putBack(sim, c)
				c.state, c.t, c.stars = "walkOut", config.WALK_OUT, 2
				table.insert(events, abandon(sim, c, 2, "selfLimit"))
				return
			end
			c.state = "queue"
			c.qlane = lane
			if c.born then
				local took = (sim.clock or 0) - c.born
				sim.shopAvg = if sim.shopAvg then sim.shopAvg * 0.9 + took * 0.1 else took
			end
			table.insert(sim.queue, c.id)
			table.insert(events, { kind = "queue", id = c.id })
		end
	end

	for _, c in table.clone(sim.customers) do
		-- hold: o boneco ainda está a caminho do balcão; o pagamento espera.
		if not c.hold then
			c.t -= dt
		end
		if c.state == "queue" then
			c.waited += dt
			-- Quem vai comer (prato pronto na hora) espera mais no caixa do
			-- restaurante: a fila de lá anda no ritmo da cozinha.
			local dinePatience = 1
			for _, line in c.basket do
				local product = products.get(line.p)
				if product and product.dine then
					dinePatience = config.DINE_PATIENCE or 1
					break
				end
			end
			if c.waited > config.QUEUE_PATIENCE * (c.patience or 1) * dinePatience then
				removeFromQueue(sim, c.id)
				putBack(sim, c)
				c.state, c.t, c.stars = "walkOut", config.WALK_OUT, 1
				table.insert(events, abandon(sim, c, 1, "slowQueue"))
			end
		elseif c.state == "fitWait" then
			-- Espera um provador livre (o de menor pid); sem paciência, desiste.
			local cabin: string? = nil
			sim.cabins = sim.cabins or {}
			local cabins = sim.cabins :: { [string]: number }
			for _, pid in sortedPids(cabinsOf(layout, config)) do
				if cabins[pid] == nil then
					cabin = pid
					break
				end
			end
			if cabin then
				cabins[cabin] = c.id
				c.state, c.cabin, c.t = "fitting", cabin, config.FIT_TIME or 15
				table.insert(events, { kind = "fit", id = c.id, cabin = cabin })
			else
				c.fitWaited = (c.fitWaited or 0) + dt
				if c.fitWaited > config.QUEUE_PATIENCE * (c.patience or 1) then
					putBack(sim, c)
					c.state, c.t, c.stars = "walkOut", config.WALK_OUT, 1
					table.insert(events, abandon(sim, c, 1, "noCabin"))
				end
			end
		elseif c.t <= 0 then
			if c.state == "walkIn" then
				local visited = {}
				for _, productId in c.wants do
					local product = products.get(productId)
					local station = if product and product.recipe
						then findStation(shop, layout, productId, config)
						else nil
					local pid = if product
							and (product.recipe or product.kit or product.sealed)
						then nil
						else findShelf(sim, shop, layout, productId)
					if product and product.sealed then
						local demo = findDemo(shop, layout, productId)
						if demo and reserveSealed(sim, shop, c, product, products, rng, config) then
							table.insert(visited, demo)
						else
							c.missing += 1
							c.missedId = c.missedId or productId
						end
					elseif product and product.kit then
						local shelves = reserveKit(sim, shop, layout, c, product)
						if shelves then
							for _, s in shelves do
								table.insert(visited, s)
							end
						else
							c.missing += 1
							c.missedId = c.missedId or productId
						end
					elseif station then
						local attended = sim.attended ~= nil and sim.attended[station.pid] == true
						local sizeId = if attended
							then upgrade(shop, station, productId, rng, config)
							else productId
						orderRecipe(shop, c, station, sizeId, rng, config, attended)
						table.insert(visited, station.pid)
					elseif pid then
						take(sim, shop, c, pid, products, rng, config)
						table.insert(visited, pid)
					else
						c.missing += 1
						c.missedId = c.missedId or productId
						-- Procura que não achou: o repositor prioriza este produto.
						if product then
							local demand = sim.demand or {}
							demand[productId] = (demand[productId] or 0) + 1
							sim.demand = demand
						end
					end
				end
				if #c.basket == 0 and rng() < config.IMPULSE_CHANCE then
					for _, pid in sortedPids(shop.shelves) do
						if entryOf(layout, pid) ~= nil and available(sim, shop, pid) > 0 then
							take(sim, shop, c, pid, products, rng, config)
							table.insert(visited, pid)
							break
						end
					end
				end
				c.state, c.t = "shopping", config.SHOP_PER_WANT * math.max(1, #visited)
				table.insert(events, { kind = "shop", id = c.id, shelves = visited })
			elseif c.state == "shopping" then
				-- Roupa no cesto e provador na loja: experimenta antes do caixa.
				local tries = false
				if config.FITTING and next(cabinsOf(layout, config)) ~= nil then
					for _, line in c.basket do
						local product = products.get(line.p)
						if product and product.fit then
							tries = true
						end
					end
				end
				if tries then
					c.state, c.fitWaited = "fitWait", 0
				else
					toCheckout(c)
				end
			elseif c.state == "fitting" then
				-- Saiu do provador: leva ou devolve cada peça experimentada. A
				-- devolvida volta à arara (a reserva some; nada é baixado).
				local cabin = c.cabin
				if cabin and sim.cabins then
					sim.cabins[cabin] = nil
				end
				c.cabin = nil
				local kept = {}
				local returned = 0
				for _, line in c.basket do
					local product = products.get(line.p)
					if product and product.fit and rng() >= (config.FIT_KEEP_CHANCE or 1) then
						returned += line.u
						local shelf = line.shelf
						if shelf then
							local r = (sim.reserved[shelf] or 0) - line.u
							sim.reserved[shelf] = if r > 0 then r else nil
						end
					else
						table.insert(kept, line)
					end
				end
				c.basket = kept
				table.insert(
					events,
					{ kind = "fitDone", id = c.id, cabin = cabin, returned = returned }
				)
				toCheckout(c)
			elseif c.state == "paying" then
				-- Antes do checkout: o cesto some no pagamento.
				local dines, sits = false, false
				for _, line in c.basket do
					local product = products.get(line.p)
					sits = sits or (product ~= nil and product.sit == true)
					if product and product.dine then
						dines = true
					end
				end
				local units, amount, byProduct, sold, costs, cups = checkout(sim, shop, c, products)
				local started = sim.payStart and sim.payStart[c.id]
				if started then
					(sim.payStart :: { [number]: number })[c.id] = nil
					local took = (sim.clock or 0) - started
					sim.serviceAvg = if sim.serviceAvg
						then sim.serviceAvg * 0.9 + took * 0.1
						else took
					if c.lane then
						sim.laneAvg = sim.laneAvg or {}
						local avg = (sim.laneAvg :: { [number]: number })[c.lane];
						(sim.laneAvg :: { [number]: number })[c.lane] = if avg
							then avg * 0.9 + took * 0.1
							else took
					end
				end
				c.stars = starsFor(c, config)
				if c.lane then
					sim.lanes[c.lane] = nil
				end
				c.state, c.t = "walkOut", config.WALK_OUT
				local seat: string? = nil
				if dines and units > 0 then
					local hadTables
					seat, hadTables = ShopLogic.freeSeat(
						sim,
						layout,
						config,
						if c.lane then laneFloors[c.lane] else ShopLogic.shoppedFloor(c, layout)
					)
					if seat then
						sim.seated = sim.seated or {}
						local seated = sim.seated :: { [string]: number }
						seated[seat] = (seated[seat] or 0) + 1
						c.state, c.t, c.seat = "dining", config.EAT_TIME or 20, seat
					elseif hadTables then
						-- Só mesas sujas ou cheias: leva para viagem e reclama.
						c.stars = math.max(1, (c.stars or 3) - 1)
					end
				elseif sits and units > 0 then
					-- Copo de açaí: senta só se sobra mesa no andar e a loja não
					-- está cheia. Sem lugar, leva na mão sem reclamar.
					local cap = sim.crowdCap or sim.spotCap or config.MAX_CUSTOMERS
					local floor = if c.lane
						then laneFloors[c.lane]
						else ShopLogic.shoppedFloor(c, layout)
					local free = ShopLogic.freeSeat(sim, layout, config, floor)
					if
						free
						and (floor == nil or (layout[free].f or 0) == floor)
						and #sim.customers <= cap * (config.SIT_MAX_LOAD or 1)
					then
						seat = free
						sim.seated = sim.seated or {}
						local seated = sim.seated :: { [string]: number }
						seated[free] = (seated[free] or 0) + 1
						c.state, c.t, c.seat = "dining", config.EAT_TIME or 20, free
						c.toGo = true
					end
				end
				table.insert(events, {
					kind = "sale",
					id = c.id,
					lane = c.lane,
					amount = amount,
					units = units,
					byProduct = byProduct,
					sold = sold,
					costs = costs,
					cups = if #cups > 0 then cups else nil,
					stars = c.stars,
				})
				if seat then
					table.insert(events, { kind = "dine", id = c.id, table = seat })
				end
			elseif c.state == "dining" then
				-- Terminou de comer: a mesa fica suja até alguém limpar.
				local seat = c.seat
				c.state, c.t, c.seat = "walkOut", config.WALK_OUT, nil
				if seat then
					sim.seated = sim.seated or {}
					sim.dirty = sim.dirty or {}
					local seated = sim.seated :: { [string]: number }
					seated[seat] = math.max(0, (seated[seat] or 1) - 1)
					-- Copo descartável vai embora com o cliente: a mesa fica limpa.
					if not c.toGo then
						(sim.dirty :: { [string]: boolean })[seat] = true
					end
					table.insert(events, { kind = "dirty", id = c.id, table = seat })
				end
			elseif c.state == "walkOut" then
				local i = table.find(sim.customers, c)
				if i then
					table.remove(sim.customers, i)
				end
				table.insert(events, { kind = "leave", id = c.id })
			end
		end
	end

	-- Caixas livres (com alguém atendendo) chamam o próximo da fila.
	for lane = 1, serving do
		if sim.lanes[lane] == nil and #sim.queue > 0 then
			-- Chama primeiro quem está na fila deste caixa (antes o primeiro
			-- da fila geral atravessava a frente dos caixas até o livre).
			-- Sem ninguém da própria fila, chama o primeiro de outro caixa do
			-- mesmo andar (nunca de outro andar).
			local at: number? = nil
			for k, qid in sim.queue do
				local qc = findCustomer(sim, qid)
				if qc and qc.qlane == lane then
					at = k
					break
				end
			end
			if not at then
				for k, qid in sim.queue do
					local qc = findCustomer(sim, qid)
					local from = qc and qc.qlane
					if
						(
							not from
							or laneFloors[from] == laneFloors[lane]
							or laneFloors[from] == nil
						)
						and (not qc or ShopLogic.laneTakes(laneSpecs[lane], qc.basket, products))
					then
						at = k
						break
					end
				end
			end
			if not at then
				continue
			end
			local id = table.remove(sim.queue, at :: number) :: number
			for _, c in sim.customers do
				if c.id == id then
					local units = basketUnits(c)
					c.state, c.lane = "paying", lane
					sim.payStart = sim.payStart or {}
					(sim.payStart :: { [number]: number })[id] = sim.clock or 0
					-- Itens preparados na hora (café) levam mais tempo no balcão.
					local prepared = 0
					for _, line in c.basket do
						local product = products.get(line.p)
						if product and product.prep then
							-- Prato de restaurante demora 3x um café.
							prepared += line.u * (if product.dine then 3 else 1)
						end
					end
					local own = laneSpecs[lane]
					c.t = (config.PAY_BASE + config.PAY_PER_UNIT * units)
							* (if own then own.pace else 1)
						+ (config.PREP_PER_UNIT or 0) * prepared * (if own then own.prep else 1)
					sim.lanes[lane] = id
					table.insert(events, { kind = "pay", id = id })
					break
				end
			end
		end
	end
	-- Caixa vendido no meio do atendimento: libera a pista.
	for lane in sim.lanes do
		if lane > lanes then
			sim.lanes[lane] = nil
		end
	end
	return events
end

-- Mesa limpa com lugar livre (a de menor pid). hadTables: o salão tem
-- alguma mesa (para saber se o cliente ficou sem lugar ou se é só balcão).
-- floor: andar onde o cliente pagou. Teste de tela adf62c0: quem comia no
-- restaurante do 3º piso ia para as mesas da praça de alimentação (as
-- primeiras da planta) e saía pela escada. Mesa do mesmo andar primeiro.
function ShopLogic.freeSeat(
	sim: Sim,
	layout: { [string]: any },
	config: any,
	floor: number?
): (string?, boolean)
	local tables = config.TABLES or {}
	local seated = sim.seated or {}
	local dirty = sim.dirty or {}
	local had = false
	local other: string? = nil
	for _, pid in sortedPids(layout) do
		local entry = layout[pid]
		local seats = type(entry) == "table" and tables[entry.i]
		if seats then
			had = true
			if not dirty[pid] and (seated[pid] or 0) < seats then
				if floor == nil or (entry.f or 0) == floor then
					return pid, true
				end
				other = other or pid
			end
		end
	end
	return other, had
end

-- Limpa uma mesa suja; devolve true se estava suja.
function ShopLogic.clean(sim: Sim, pid: string): boolean
	local dirty = sim.dirty
	if dirty and dirty[pid] then
		dirty[pid] = nil
		return true
	end
	return false
end

-- O dono saiu: a simulação é descartada. Nada a devolver, porque o perfil
-- só muda no pagamento.
function ShopLogic.closeAll(sim: Sim)
	sim.customers, sim.queue, sim.lanes, sim.reserved = {}, {}, {}, {}
	sim.seated, sim.dirty, sim.cabins, sim.depot = {}, {}, {}, {}
	sim.payStart = {}
end

-- Unidades livres de uma prateleira (para a interface e os testes).
function ShopLogic.available(sim: Sim, shop: any, pid: string): number
	return available(sim, shop, pid)
end

function ShopLogic.isValid(shop: any): boolean
	if type(shop.shelves) ~= "table" or type(shop.open) ~= "boolean" then
		return false
	end
	for pid, s in shop.shelves do
		if type(pid) ~= "string" or type(s) ~= "table" or type(s.p) ~= "string" then
			return false
		end
		if type(s.u) ~= "number" or s.u < 0 or math.floor(s.u) ~= s.u then
			return false
		end
	end
	if shop.station ~= nil then
		if type(shop.station) ~= "table" then
			return false
		end
		for pid, stock in shop.station do
			if type(pid) ~= "string" or type(stock) ~= "table" then
				return false
			end
			for k, q in stock do
				if type(k) ~= "string" or type(q) ~= "number" or q ~= q or q < 0 then
					return false
				end
			end
		end
	end
	local r, st = shop.rating, shop.stats
	if type(r) ~= "table" or type(r.avg) ~= "number" or type(r.n) ~= "number" then
		return false
	end
	if type(st) ~= "table" then
		return false
	end
	for _, k in { "sales", "units", "customers", "lost" } do
		if type(st[k]) ~= "number" or st[k] < 0 then
			return false
		end
	end
	return type(shop.prices) == "table"
		and type(shop.xp) == "number"
		and type(shop.level) == "number"
end

return ShopLogic
