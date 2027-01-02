--!strict
--[[
	SupplyIndex: lista do fornecedor sem Roblox (V50).

	Junta cada produto com a categoria (Config/SupplyTree), conta quantos há em
	cada nó da árvore, filtra, ordena e calcula as unidades que o jogador tem.
	Cada produto tem uma linha só; a interface desenha apenas as visíveis.
]]

local function load(name: string, folder: string?): any
	if script ~= nil then
		local parent: any = if folder then script.Parent.Parent[folder] else script.Parent
		return require(parent[name])
	end
	return (require :: any)(if folder then `../{folder}/{name}` else `./{name}`)
end

local BakeryLogic = load("BakeryLogic")
local CatalogFind = load("CatalogFind")
local CatalogSearch = load("CatalogSearch")
local OrderLogic = load("OrderLogic")
local RecipeLogic = load("RecipeLogic")
local ShopLogic = load("ShopLogic")
local Bakery = load("Bakery", "Config")
local Machines = load("Machines", "Config")
local SupplyTree = load("SupplyTree", "Config")
local SupplyWords = load("SupplyWords", "Config")

local SupplyIndex = {}

export type Entry = {
	id: string,
	product: any,
	at: string, -- "market.grocery.rice"
	order: number, -- posição do catálogo
	name: string, -- no idioma da tela
	title: string, -- sem a marca, que aparece à parte
	brand: string?,
	gain: number,
	margin: number,
	cost: number, -- uma unidade
}
export type Index = {
	list: { Entry },
	byId: { [string]: Entry },
	count: { [string]: number }, -- por nó, somando os filhos
	finder: any?,
}
export type Have = { shelf: number, storage: number, dock: number, transit: number }

-- `text(key, locale)` devolve o texto ou nil.
function SupplyIndex.build(
	products: any,
	text: (key: string, locale: string) -> string?,
	locale: string
): Index
	local index: Index = { list = {}, byId = {}, count = {}, finder = nil }
	local places: { [string]: string } = {}
	for n, p in products.LIST do
		if not OrderLogic.buyable(p) then
			continue
		end
		local family = p.family or p.id
		local at = places[family]
		if not at then
			local base = text(`family.{family}`, "pt-br") or text(`product.{p.id}`, "pt-br") or p.id
			at = SupplyTree.place(p.category, family, CatalogSearch.normalize(base)) or ""
			places[family] = at
		end
		local gain, margin = OrderLogic.profit(p)
		local name = text(`product.{p.id}`, locale) or p.id
		local title = name
		if p.brand then
			local from, to = string.find(name, ` {p.brand}`, 1, true)
			if from and to then
				title = string.sub(name, 1, from - 1) .. string.sub(name, to + 1)
			end
		end
		local entry: Entry = {
			id = p.id,
			product = p,
			at = at,
			order = n,
			name = name,
			title = title,
			brand = p.brand,
			gain = gain,
			margin = margin,
			cost = OrderLogic.unitCost(p),
		}
		table.insert(index.list, entry)
		index.byId[p.id] = entry
		local node = ""
		for part in string.gmatch(at, "[^%.]+") do
			node = if node == "" then part else `{node}.{part}`
			index.count[node] = (index.count[node] or 0) + 1
		end
	end
	return index
end

-- Busca por nome (duas línguas), categoria, marca e termos parecidos. O
-- índice de palavras é montado na primeira busca.
function SupplyIndex.search(
	index: Index,
	query: string,
	text: (key: string, locale: string) -> string?
): { [string]: number }
	if not index.finder then
		local docs = {}
		local labels: { [string]: { string } } = {}
		for _, e in index.list do
			if not labels[e.at] then
				local sector, group = string.match(e.at, "^([^%.]+)%.([^%.]+)")
				local out = {}
				for _, node in { e.at, `{sector}.{group}` } do
					for _, lang in { "pt-br", "en" } do
						table.insert(out, text(`supplycat.{node}`, lang) or "")
					end
				end
				labels[e.at] = out
			end
			table.insert(docs, {
				id = e.id,
				names = `{text(`product.{e.id}`, "pt-br") or ""} {text(`product.{e.id}`, "en") or ""}`,
				extra = e.brand or "",
				labels = labels[e.at],
			})
		end
		index.finder = CatalogFind.new(docs, SupplyWords)
	end
	local rank: { [string]: number } = {}
	for n, id in CatalogFind.find(index.finder, query) do
		rank[id] = n
	end
	return rank
end

-- Unidades do jogador por lugar. `shop`, `shelves` e `vehicle` vêm do estado.
function SupplyIndex.have(shop: any, shelves: any, vehicle: any, products: any): { [string]: Have }
	local out: { [string]: Have } = {}
	local function at(id: string): Have
		local h = out[id]
		if not h then
			h = { shelf = 0, storage = 0, dock = 0, transit = 0 }
			out[id] = h
		end
		return h
	end
	local function boxes(id: string, n: number): number
		local p = products.get(id)
		return if p then p.unitsPerBox * n else 0
	end
	for _, s in shelves or {} do
		if s.p and (s.u or 0) > 0 then
			at(s.p).shelf += s.u
		end
	end
	for id, n in shop.stock or {} do
		at(id).storage += boxes(id, n)
	end
	for id, u in shop.partial or {} do
		at(id).storage += u
	end
	for id, n in shop.dock or {} do
		at(id).dock += boxes(id, n)
	end
	for id, u in shop.dockOpen or {} do
		at(id).dock += u
	end
	if shop.hand then
		at(shop.hand.p).dock += shop.hand.u
	end
	for _, d in shop.pending or {} do
		at(d.p).transit += d.u or boxes(d.p, d.b)
	end
	for _, order in shop.orders or {} do
		for _, line in order.l do
			at(line.p).transit += line.u - line.g
		end
	end
	if shop.pickup then
		at(shop.pickup.p).transit += boxes(shop.pickup.p, shop.pickup.n - shop.pickup.got)
	end
	if vehicle then
		for id, n in vehicle.cargo or {} do
			at(id).transit += boxes(id, n)
		end
		for id, u in vehicle.cargoOpen or {} do
			at(id).transit += u
		end
	end
	return out
end

function SupplyIndex.total(h: Have?): number
	return if h then h.shelf + h.storage + h.dock + h.transit else 0
end

-- Expositores e estações que vendem este produto, em ordem de id.
function SupplyIndex.sellers(product: any, store: any): { string }
	local out = {}
	for id, d in store.DISPLAYS do
		if ShopLogic.accepts(d.kind, product, store) then
			table.insert(out, id)
		end
	end
	-- Mesma regra do servidor (ShopLogic.stationAdd): o cardápio usa o ingrediente.
	local ingredient = product.ingredient
	if ingredient then
		for id, s in store.STATIONS do
			if RecipeLogic.MENUS[s.menu].cost[ingredient.key] ~= nil then
				table.insert(out, id)
			end
		end
	end
	if ingredient then
		for id, oven in Bakery.OVENS do
			if BakeryLogic.uses(oven, ingredient.key, Bakery) then
				table.insert(out, id)
			end
		end
	end
	for id in Machines.LIST do
		if Machines.accepts(id, product) then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

export type Context = {
	book: any, -- SupplySync
	have: { [string]: Have },
	owned: { [string]: boolean }, -- itens construídos (id do catálogo)
	assigned: { [string]: boolean }?, -- produtos fixados em expositor
	cash: number,
	level: number,
	store: any,
}

-- "Já trabalho com ele": comprou, vendeu, fixou ou tem em algum lugar.
local function known(e: Entry, c: Context): boolean
	return c.have[e.id] ~= nil
		or c.book.got[e.id] ~= nil
		or c.book.sold[e.id] ~= nil
		or (c.assigned ~= nil and c.assigned[e.id] == true)
end

-- Estoque baixo: menos de uma caixa em tudo que já chegou.
function SupplyIndex.isLow(e: Entry, c: Context): boolean
	local h = c.have[e.id]
	local here = if h then h.shelf + h.storage + h.dock else 0
	return known(e, c) and here < e.product.unitsPerBox
end

local RECENT_DAYS = 7

local function passes(e: Entry, key: string, c: Context, now: number, sells: any): boolean
	local h = c.have[e.id]
	if key == "fav" then
		return c.book.fav[e.id] == true
	elseif key == "recent" then
		local at = c.book.got[e.id]
		return at ~= nil and now - at <= RECENT_DAYS * 86400
	elseif key == "never" then
		return c.book.got[e.id] == nil and h == nil
	elseif key == "low" then
		return SupplyIndex.isLow(e, c)
	elseif key == "out" then
		return known(e, c) and (h == nil or h.shelf + h.storage + h.dock == 0)
	elseif key == "transit" then
		return h ~= nil and h.transit > 0
	elseif key == "stored" then
		return h ~= nil and h.storage > 0
	elseif key == "equipment" then
		return sells(e.product)
	elseif key == "afford" then
		return e.product.unlockLevel <= c.level and OrderLogic.goods(e.product, 1) <= c.cash
	end
	return true
end

-- Lista final: nó da árvore + filtros (todos juntos) + busca + ordem.
function SupplyIndex.select(
	index: Index,
	node: string?,
	view: { sort: string?, f: { string } },
	rank: { [string]: number }?,
	c: Context,
	now: number
): { Entry }
	local prefix = if node then node .. "." else nil
	local cache: { [string]: boolean } = {}
	local function sells(product: any): boolean
		local key = product.display .. product.category
		if cache[key] == nil then
			cache[key] = false
			for _, id in SupplyIndex.sellers(product, c.store) do
				if c.owned[id] then
					cache[key] = true
				end
			end
		end
		return cache[key]
	end
	local out: { Entry } = {}
	for _, e in index.list do
		if prefix and e.at ~= node and string.sub(e.at, 1, #prefix) ~= prefix then
			continue
		end
		if rank and not rank[e.id] then
			continue
		end
		local ok = true
		for _, key in view.f do
			if not passes(e, key, c, now, sells) then
				ok = false
				break
			end
		end
		if ok then
			table.insert(out, e)
		end
	end
	local sort = view.sort
	local value: ((e: Entry) -> number)? = nil
	if sort == "cheap" then
		value = function(e)
			return e.cost
		end
	elseif sort == "expensive" then
		value = function(e)
			return -e.cost
		end
	elseif sort == "margin" then
		value = function(e)
			return -e.margin
		end
	elseif sort == "profit" then
		value = function(e)
			return -e.gain
		end
	elseif sort == "sold" then
		value = function(e)
			return -(c.book.sold[e.id] or 0)
		end
	elseif sort == "recent" then
		value = function(e)
			return -(c.book.got[e.id] or 0)
		end
	elseif sort == nil and rank then
		value = function(e)
			return rank[e.id]
		end
	end
	local key: { [string]: number } = {}
	local names: { [string]: string } = {}
	if value then
		for _, e in out do
			key[e.id] = value(e)
		end
	elseif sort == "name" then
		for _, e in out do
			names[e.id] = CatalogSearch.normalize(e.name)
		end
	end
	if value or sort == "name" then
		table.sort(out, function(a, b)
			if value and key[a.id] ~= key[b.id] then
				return key[a.id] < key[b.id]
			elseif not value and names[a.id] ~= names[b.id] then
				return names[a.id] < names[b.id]
			end
			return a.order < b.order
		end)
	end
	return out
end

-- Carrinho dos produtos com estoque baixo: completa cada um até `target` un.
-- `target` nil = uma caixa. Respeita o nível e o limite de linhas.
function SupplyIndex.topUp(
	entries: { Entry },
	c: Context,
	target: number?
): { { p: string, u: number } }
	local out = {}
	for _, e in entries do
		if #out >= OrderLogic.MAX_LINES then
			break
		end
		local want = target or e.product.unitsPerBox
		local missing = math.min(OrderLogic.MAX_UNITS, want - SupplyIndex.total(c.have[e.id]))
		if missing > 0 and e.product.unlockLevel <= c.level then
			table.insert(out, { p = e.id, u = missing })
		end
	end
	return out
end

return SupplyIndex
