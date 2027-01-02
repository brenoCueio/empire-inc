--!strict
--[[
	BakeryLogic: regras puras da padaria (sem Roblox).

	shop.ovens[pid] = { s = { [ingrediente] = quantidade }, j = { { r, t } } }
	  r = receita (Config/Bakery), t = segundos que faltam (0 = pronta).
	shop.baked = { n = { [produto] = unidades assadas }, lost = { ... },
	  own = { [produto] = assadas aqui e ainda não vendidas } }

	Nada some nem duplica: o ingrediente sai do forno quando a fornada começa; a
	fornada só vira mercadoria quando alguém a tira; vender o forno devolve tudo.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local ShopLogic = if script ~= nil
	then require(script.Parent.ShopLogic)
	else (require :: any)("./ShopLogic")
local StockLogic = if script ~= nil
	then require(script.Parent.StockLogic)
	else (require :: any)("./StockLogic")

local BakeryLogic = {}

export type Job = { r: string, t: number }
export type Oven = { s: { [string]: number }, j: { Job } }
export type Plan = {
	kind: string, -- "start" | "take"
	pid: string,
	product: string,
	to: string?, -- vitrine de destino (nil = depósito)
}
export type BakeError =
	"not_oven"
	| "unknown_recipe"
	| "wrong_oven"
	| "no_slot"
	| "no_ingredients"
	| "not_ready"
	| "hands_full"
	| "wrong_ingredient"
	| "full"

function BakeryLogic.ovenOf(layout: { [string]: any }, pid: string, config: any): any?
	local entry = layout[pid]
	return if type(entry) == "table" then config.OVENS[entry.i] else nil
end

function BakeryLogic.recipe(id: string, config: any): any?
	for _, r in config.RECIPES do
		if r.id == id then
			return r
		end
	end
	return nil
end

-- Fornos da planta, na ordem de compra (p2 antes de p10).
function BakeryLogic.ovens(layout: { [string]: any }, config: any): { string }
	local out = {}
	for pid in layout do
		if BakeryLogic.ovenOf(layout, pid, config) then
			table.insert(out, pid)
		end
	end
	table.sort(out, function(a, b)
		return if #a ~= #b then #a < #b else a < b
	end)
	return out
end

-- Estado do forno (sem criar nada no perfil).
function BakeryLogic.get(shop: any, pid: string): Oven
	return (shop.ovens and shop.ovens[pid]) or { s = {}, j = {} }
end

local function open(shop: any, pid: string): Oven
	shop.ovens = shop.ovens or {}
	local oven = shop.ovens[pid]
	if not oven then
		oven = { s = {}, j = {} }
		shop.ovens[pid] = oven
	end
	return oven
end

function BakeryLogic.hasIngredients(stock: { [string]: number }, recipe: any): boolean
	for key, q in recipe.needs do
		if (stock[key] or 0) < q then
			return false
		end
	end
	return true
end

-- Quantas fornadas o que está no forno ainda rende.
function BakeryLogic.batches(stock: { [string]: number }, recipe: any): number
	local n = math.huge
	for key, q in recipe.needs do
		n = math.min(n, (stock[key] or 0) // q)
	end
	return if n == math.huge then 0 else n
end

-- Custo dos ingredientes de uma fornada, pelo preço da caixa do fornecedor.
function BakeryLogic.cost(recipe: any, products: any): number
	local total = 0
	for key, q in recipe.needs do
		local p = products.ingredientFor(key)
		if p then
			total += q * p.boxCost / (p.unitsPerBox * p.ingredient.per)
		end
	end
	return total
end

-- Receita ligada para o padeiro? (mesmo cardápio das estações: shop.menuOff)
function BakeryLogic.recipeOn(shop: any, pid: string, id: string): boolean
	return ShopLogic.menuOn(shop, pid, id)
end

function BakeryLogic.setRecipe(
	shop: any,
	layout: { [string]: any },
	pid: string,
	id: string,
	on: boolean,
	config: any
): (boolean, BakeError?)
	local spec = BakeryLogic.ovenOf(layout, pid, config)
	local recipe = BakeryLogic.recipe(id, config)
	if not spec then
		return false, "not_oven"
	elseif not recipe then
		return false, "unknown_recipe"
	elseif not spec.groups[recipe.group] then
		return false, "wrong_oven"
	end
	shop.menuOff = shop.menuOff or {}
	local off = shop.menuOff[pid] or {}
	off[id] = if on then nil else true
	shop.menuOff[pid] = if next(off) then off else nil
	return true, nil
end

-- ------------------------------------------------------------ ingredientes

-- O forno usa este ingrediente?
function BakeryLogic.uses(spec: any, key: string, config: any): boolean
	for _, r in config.RECIPES do
		if spec.groups[r.group] and r.needs[key] then
			return true
		end
	end
	return false
end

-- Põe unidades inteiras de um ingrediente; devolve quantas entraram.
function BakeryLogic.add(
	shop: any,
	layout: { [string]: any },
	pid: string,
	product: any,
	units: number,
	config: any
): (number, BakeError?)
	local spec = BakeryLogic.ovenOf(layout, pid, config)
	if not spec then
		return 0, "not_oven"
	end
	local ing = product and product.ingredient
	if not ing or not BakeryLogic.uses(spec, ing.key, config) then
		return 0, "wrong_ingredient"
	end
	local have = BakeryLogic.get(shop, pid).s[ing.key] or 0
	local fit = math.min(units, ((config.CAP[ing.key] or 0) - have) // ing.per)
	if fit <= 0 then
		return 0, "full"
	end
	open(shop, pid).s[ing.key] = have + fit * ing.per
	return fit, nil
end

-- Abastece com a caixa da mão; a sobra fica na mão.
function BakeryLogic.fillFromHand(
	shop: any,
	layout: { [string]: any },
	pid: string,
	products: any,
	config: any
): (boolean, BakeError?, number)
	local hand = shop.hand
	if not hand then
		return false, "wrong_ingredient", 0
	end
	local used, err = BakeryLogic.add(shop, layout, pid, products.get(hand.p), hand.u, config)
	if used <= 0 then
		return false, err, 0
	end
	hand.u -= used
	if hand.u <= 0 then
		shop.hand = nil
	end
	return true, nil, used
end

-- Ingredientes que o repositor deve trazer a este forno: só os de receitas
-- ligadas que dá para completar com o que há no forno e no depósito. Assim o
-- queijo da lanchonete não vai parar num forno que só faz pratos.
local function wanted(shop: any, pid: string, spec: any, products: any, config: any)
	local stock = BakeryLogic.get(shop, pid).s
	local out: { [string]: boolean } = {}
	for _, r in config.RECIPES do
		if spec.groups[r.group] and BakeryLogic.recipeOn(shop, pid, r.id) then
			local viable = true
			for key, q in r.needs do
				local p = products.ingredientFor(key)
				local depot = p
					and (shop.stock[p.id] or 0) + ((shop.partial and shop.partial[p.id]) or 0)
				if (stock[key] or 0) < q and (depot or 0) <= 0 then
					viable = false
				end
			end
			if viable then
				for key in r.needs do
					out[key] = true
				end
			end
		end
	end
	return out
end

-- Forno e ingrediente mais vazios que o depósito pode atender. busy: pids que
-- outro repositor já atende; off: fornos sem acesso.
function BakeryLogic.restockPlan(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any,
	busy: { [string]: boolean }?,
	off: { [string]: any }?
): (string?, string?, number)
	local bestPid, bestProduct, bestFill = nil, nil, math.huge
	for _, pid in BakeryLogic.ovens(layout, config) do
		if not (busy and busy[pid]) and not (off and off[pid]) then
			local stock = BakeryLogic.get(shop, pid).s
			local keys = {}
			local spec = BakeryLogic.ovenOf(layout, pid, config)
			for key in wanted(shop, pid, spec, products, config) do
				table.insert(keys, key)
			end
			table.sort(keys)
			for _, key in keys do
				local p = products.ingredientFor(key)
				local cap = config.CAP[key]
				local depot = (shop.stock[p.id] or 0) + ((shop.partial and shop.partial[p.id]) or 0)
				local have = stock[key] or 0
				-- A viagem vale a pena com meio pote ou meia caixa de espaço.
				local worth =
					math.min(math.ceil(p.unitsPerBox / 2), math.ceil(cap / p.ingredient.per / 2))
				local fill = have / cap
				if depot > 0 and (cap - have) // p.ingredient.per >= worth and fill < bestFill then
					bestPid, bestProduct, bestFill = pid, p.id, fill
				end
			end
		end
	end
	return bestPid, bestProduct, bestFill
end

-- Leva uma caixa (a aberta primeiro) do depósito ao forno.
function BakeryLogic.restockApply(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any,
	pid: string,
	productId: string
): boolean
	local product = products.get(productId)
	if not product then
		return false
	end
	shop.partial = shop.partial or {}
	local loose = shop.partial[productId] or 0
	if loose <= 0 and (shop.stock[productId] or 0) <= 0 then
		return false
	end
	local units = if loose > 0 then loose else product.unitsPerBox
	local used = BakeryLogic.add(shop, layout, pid, product, units, config)
	if used <= 0 then
		return false
	end
	if loose > 0 then
		shop.partial[productId] = nil
	else
		shop.stock[productId] -= 1
		if shop.stock[productId] <= 0 then
			shop.stock[productId] = nil
		end
	end
	if units > used then
		StockLogic.addUnits(shop.stock, shop.partial, productId, units - used, product.unitsPerBox)
	end
	return true
end

-- ---------------------------------------------------------------- fornadas

function BakeryLogic.start(
	shop: any,
	layout: { [string]: any },
	pid: string,
	id: string,
	config: any
): (boolean, BakeError?)
	local spec = BakeryLogic.ovenOf(layout, pid, config)
	local recipe = BakeryLogic.recipe(id, config)
	if not spec then
		return false, "not_oven"
	elseif not recipe then
		return false, "unknown_recipe"
	elseif not spec.groups[recipe.group] then
		return false, "wrong_oven"
	end
	local oven = BakeryLogic.get(shop, pid)
	if #oven.j >= spec.slots then
		return false, "no_slot"
	elseif not BakeryLogic.hasIngredients(oven.s, recipe) then
		return false, "no_ingredients"
	end
	oven = open(shop, pid)
	for key, q in recipe.needs do
		local left = oven.s[key] - q
		oven.s[key] = if left > 0 then left else nil
	end
	table.insert(oven.j, { r = id, t = recipe.seconds / spec.speed })
	return true, nil
end

-- Passa o tempo; devolve as fornadas que ficaram prontas agora.
function BakeryLogic.step(
	shop: any,
	layout: { [string]: any },
	dt: number,
	config: any
): { { pid: string, r: string } }
	local out = {}
	for pid, oven in shop.ovens or {} do
		if BakeryLogic.ovenOf(layout, pid, config) then
			for _, job in oven.j do
				if job.t > 0 then
					job.t = math.max(0, job.t - dt)
					if job.t <= 0 then
						table.insert(out, { pid = pid, r = job.r })
					end
				end
			end
		end
	end
	return out
end

local function readyIndex(oven: Oven, id: string?): number?
	for i, job in oven.j do
		if job.t <= 0 and (id == nil or job.r == id) then
			return i
		end
	end
	return nil
end

local function noteBaked(shop: any, id: string, units: number)
	shop.baked = shop.baked or { n = {}, lost = {} }
	shop.baked.n[id] = (shop.baked.n[id] or 0) + units
	shop.baked.own = shop.baked.own or {}
	shop.baked.own[id] = (shop.baked.own[id] or 0) + units
end

-- Baixa das assadas aqui (primeiro elas, depois as compradas prontas).
local function useOwn(shop: any, id: string, units: number): number
	local own = shop.baked and shop.baked.own
	local n = math.min(units, (own and own[id]) or 0)
	if n > 0 then
		own[id] = if own[id] > n then own[id] - n else nil
	end
	return n
end

-- Finanças: quanto da venda de cada produto saiu do forno da casa. Pão de queijo
-- e croissant são da cafeteria quando comprados prontos; assados aqui, a receita
-- é da padaria, que pagou o padeiro e os ingredientes. Não muda o estado.
function BakeryLogic.ownSales(
	shop: any,
	values: { [string]: number },
	sold: { [string]: number },
	config: any
): { [string]: number }
	local out: { [string]: number } = {}
	local own = shop.baked and shop.baked.own or {}
	for id, units in sold do
		local n = math.min(units, own[id] or 0)
		if n > 0 and values[id] and BakeryLogic.recipe(id, config) then
			out[id] = math.floor(values[id] * n / units + 0.5)
		end
	end
	return out
end

-- Finanças: o pão assado aqui custou os ingredientes, não a caixa pronta.
-- Corrige `costs` (custo por produto da venda) com as unidades vendidas e
-- devolve a parte do custo que é das assadas aqui.
function BakeryLogic.soldCosts(
	shop: any,
	costs: { [string]: number },
	sold: { [string]: number },
	products: any,
	config: any
): { [string]: number }
	local ownCosts: { [string]: number } = {}
	for id, units in sold do
		local recipe = BakeryLogic.recipe(id, config)
		local n = if recipe and costs[id] then useOwn(shop, id, units) else 0
		if n > 0 then
			local product = products.get(id)
			local each = BakeryLogic.cost(recipe, products) / product.unitsPerBox
			local saved = product.boxCost / product.unitsPerBox - each
			costs[id] = math.max(0, costs[id] - n * saved)
			ownCosts[id] = math.min(costs[id], n * each)
		end
	end
	return ownCosts
end

-- O jogador tira uma fornada pronta com as mãos vazias (vira caixa na mão).
function BakeryLogic.take(
	shop: any,
	layout: { [string]: any },
	pid: string,
	id: string?,
	products: any,
	config: any
): (boolean, BakeError?, number)
	if not BakeryLogic.ovenOf(layout, pid, config) then
		return false, "not_oven", 0
	elseif shop.hand then
		return false, "hands_full", 0
	end
	local oven = BakeryLogic.get(shop, pid)
	local i = readyIndex(oven, id)
	local product = i and products.get(oven.j[i].r)
	if not i or not product then
		return false, "not_ready", 0
	end
	table.remove(oven.j, i)
	shop.hand = { p = product.id, u = product.unitsPerBox }
	noteBaked(shop, product.id, product.unitsPerBox)
	return true, nil, product.unitsPerBox
end

-- Pão vencido na vitrine (ShopLogic.spoil) entra na conta de perdas.
function BakeryLogic.noteLost(shop: any, id: string, units: number, config: any)
	if shop.baked and BakeryLogic.recipe(id, config) then
		shop.baked.lost[id] = (shop.baked.lost[id] or 0) + units
		useOwn(shop, id, units)
	end
end

-- ----------------------------------------------------------------- padeiro

-- Vitrine que recebe o produto: a que já o tem, a fixada nele, ou uma livre.
function BakeryLogic.target(
	shop: any,
	layout: { [string]: any },
	id: string,
	products: any,
	store: any
): string?
	local product = products.get(id)
	local best: string?, rank = nil, math.huge
	for _, d in ShopLogic.displays(layout, store) do
		if product and ShopLogic.accepts(d.kind, product, store) then
			local shelf = shop.shelves[d.pid]
			local units = if shelf then shelf.u else 0
			local fixed = ShopLogic.assigned(shop, d.pid)
			local free = units <= 0 or shelf.p == id
			local room = d.units - units
			if
				free
				and (fixed == nil or fixed == id)
				and room >= math.ceil(product.unitsPerBox / 2)
			then
				local r = if units > 0 then 0 elseif fixed then 1 else 2
				if r < rank then
					best, rank = d.pid, r
				end
			end
		end
	end
	return best
end

-- O que o padeiro pode assar sem deixar fornada presa. Uma fornada sem vitrine
-- e com o depósito cheio ocupava o forno para sempre (visto no shopping de
-- teste). Um produto precisa de vitrine própria (que já o expõe ou fixada
-- nele) ou de uma livre que nenhuma outra fornada espere.
function BakeryLogic.homes(
	shop: any,
	layout: { [string]: any },
	products: any,
	store: any,
	config: any
): { [string]: boolean }
	local own: { [string]: boolean } = {}
	local free = 0
	local sample = products.get(config.RECIPES[1].id)
	for _, d in ShopLogic.displays(layout, store) do
		if ShopLogic.accepts(d.kind, sample, store) then
			local shelf = shop.shelves[d.pid]
			local fixed = ShopLogic.assigned(shop, d.pid)
			if shelf and shelf.u > 0 and (fixed == nil or fixed == shelf.p) then
				own[shelf.p] = true
			elseif fixed and not (shelf and shelf.u > 0) then
				own[fixed] = true
			elseif not fixed then
				free += 1
			end
		end
	end
	local waiting: { [string]: boolean } = {}
	for _, oven in shop.ovens or {} do
		for _, job in oven.j do
			if not own[job.r] and not waiting[job.r] then
				waiting[job.r] = true
				free -= 1
			end
		end
	end
	local out = {}
	for _, r in config.RECIPES do
		out[r.id] = own[r.id] == true or (if waiting[r.id] then free >= 0 else free > 0)
	end
	return out
end

-- Unidades do produto em toda a empresa, contando o que está no forno.
function BakeryLogic.onHand(shop: any, id: string, products: any): number
	local product = products.get(id)
	local box = if product then product.unitsPerBox else 0
	local n = (shop.stock[id] or 0) * box + ((shop.partial and shop.partial[id]) or 0)
	n += ((shop.dock and shop.dock[id]) or 0) * box
	for _, s in shop.shelves do
		if s.p == id then
			n += s.u
		end
	end
	if shop.hand and shop.hand.p == id then
		n += shop.hand.u
	end
	for _, oven in shop.ovens or {} do
		for _, job in oven.j do
			if job.r == id then
				n += box
			end
		end
	end
	return n
end

-- Próxima tarefa: tirar o que está pronto; senão, assar o que mais falta.
-- busy: fornos que outro padeiro já atende; off: fornos sem acesso.
function BakeryLogic.bakerPlan(
	shop: any,
	layout: { [string]: any },
	products: any,
	store: any,
	config: any,
	busy: { [string]: boolean }?,
	off: { [string]: any }?
): Plan?
	local pids = {}
	for _, pid in BakeryLogic.ovens(layout, config) do
		if not (busy and busy[pid]) and not (off and off[pid]) then
			table.insert(pids, pid)
		end
	end
	local depotRoom = StockLogic.stored(shop) + 1 <= (StockLogic.capacity(layout, products))
	for _, pid in pids do
		for _, job in BakeryLogic.get(shop, pid).j do
			if job.t <= 0 then
				local to = BakeryLogic.target(shop, layout, job.r, products, store)
				if to or depotRoom then
					return { kind = "take", pid = pid, product = job.r, to = to }
				end
			end
		end
	end
	local homes = BakeryLogic.homes(shop, layout, products, store, config)
	for _, pid in pids do
		local spec = BakeryLogic.ovenOf(layout, pid, config)
		local oven = BakeryLogic.get(shop, pid)
		if #oven.j < spec.slots then
			local best, bestShare = nil, config.TARGET
			for _, r in config.RECIPES do
				if
					spec.groups[r.group]
					and homes[r.id]
					and BakeryLogic.recipeOn(shop, pid, r.id)
					and BakeryLogic.hasIngredients(oven.s, r)
				then
					local share = BakeryLogic.onHand(shop, r.id, products)
						/ products.get(r.id).unitsPerBox
					if share < bestShare then
						best, bestShare = r.id, share
					end
				end
			end
			if best then
				return { kind = "start", pid = pid, product = best }
			end
		end
	end
	return nil
end

-- O padeiro chegou: começa a fornada, ou põe a pronta na vitrine (a sobra vai
-- ao depósito).
function BakeryLogic.bakerApply(
	shop: any,
	layout: { [string]: any },
	plan: Plan,
	products: any,
	store: any,
	config: any
): boolean
	if plan.kind == "start" then
		return (BakeryLogic.start(shop, layout, plan.pid, plan.product, config))
	end
	local oven = BakeryLogic.get(shop, plan.pid)
	local i = readyIndex(oven, plan.product)
	local product = products.get(plan.product)
	if not i or not product then
		return false
	end
	local to = BakeryLogic.target(shop, layout, plan.product, products, store)
	if not to and StockLogic.stored(shop) + 1 > (StockLogic.capacity(layout, products)) then
		return false
	end
	table.remove(oven.j, i)
	local left = product.unitsPerBox
	if to then
		local display = ShopLogic.displayOf(layout, to, store)
		local shelf = shop.shelves[to]
		local current = if shelf and shelf.p == plan.product then shelf.u else 0
		local put = math.min(left, display.units - current)
		shop.shelves[to] = { p = plan.product, u = current + put }
		left -= put
	end
	if left > 0 then
		shop.partial = shop.partial or {}
		StockLogic.addUnits(shop.stock, shop.partial, product.id, left, product.unitsPerBox)
	end
	noteBaked(shop, product.id, product.unitsPerBox)
	return true
end

-- ------------------------------------------------------------------- perfil

-- Forno vendido: ingredientes e fornadas voltam ao depósito (a que ainda
-- assava volta como ingrediente).
function BakeryLogic.reconcile(shop: any, layout: { [string]: any }, products: any, config: any)
	for pid, oven in shop.ovens or {} do
		if not BakeryLogic.ovenOf(layout, pid, config) then
			shop.partial = shop.partial or {}
			for _, job in oven.j do
				local recipe = BakeryLogic.recipe(job.r, config)
				local product = products.get(job.r)
				if job.t <= 0 and product then
					shop.stock[product.id] = (shop.stock[product.id] or 0) + 1
					noteBaked(shop, product.id, product.unitsPerBox)
				elseif recipe then
					for key, q in recipe.needs do
						oven.s[key] = (oven.s[key] or 0) + q
					end
				end
			end
			for key, q in oven.s do
				local p = products.ingredientFor(key)
				local units = if p then q // p.ingredient.per else 0
				if units > 0 then
					StockLogic.addUnits(shop.stock, shop.partial, p.id, units, p.unitsPerBox)
				end
			end
			shop.ovens[pid] = nil
		end
	end
end

local function isCount(v: any, max: number): boolean
	return type(v) == "number" and v == v and v >= 0 and v <= max
end

local function isCounts(t: any): boolean
	if type(t) ~= "table" then
		return false
	end
	for k, v in t do
		if type(k) ~= "string" or not isCount(v, 1e12) then
			return false
		end
	end
	return true
end

function BakeryLogic.isValid(ovens: any, baked: any): boolean
	if baked ~= nil then
		if
			type(baked) ~= "table"
			or not isCounts(baked.n)
			or not isCounts(baked.lost)
			or not isCounts(baked.own or {})
		then
			return false
		end
	end
	if ovens == nil then
		return true
	elseif type(ovens) ~= "table" then
		return false
	end
	for pid, oven in ovens do
		if type(pid) ~= "string" or type(oven) ~= "table" or not isCounts(oven.s) then
			return false
		elseif type(oven.j) ~= "table" or #oven.j > 8 then
			return false
		end
		for _, job in oven.j do
			if type(job) ~= "table" or type(job.r) ~= "string" or not isCount(job.t, 3600) then
				return false
			end
		end
	end
	return true
end

return BakeryLogic
