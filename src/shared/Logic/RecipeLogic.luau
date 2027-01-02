--!strict
--[[
	RecipeLogic: montagem por receita (açaiteria, sorveteria, lanchonete).

	Estoque da estação em unidades de medida (ml, g, un.). Uma receita tem
	tamanho (copo), base fixa em ml e complementos em gramas com limite de
	porção. Montar é atômico: confere tudo antes, inclusive o copo, e só então
	baixa. Duas estações disputando a última porção: só uma monta; a outra
	recebe uma alternativa (outro tamanho que ainda dá).

	Custo da montagem = Σ quantidade × custo por unidade de medida, para mostrar
	a margem de cada pedido e o efeito dos adicionais.
]]

local RecipeLogic = {}

export type Stock = { [string]: number }
export type Size = {
	id: string,
	cup: string,
	base: { [string]: number }, -- ingrediente -> quantidade
	extrasMax: number, -- gramas de complementos permitidos
	price: number, -- preço de venda (sem adicionais)
}
export type Order = {
	size: string,
	flavor: string?, -- só em cardápio com sabores; nil = o tradicional
	extras: { [string]: number }?,
	remove: { [string]: boolean }?,
}

-- Açaí no copo (ml de açaí e creme; complementos em g). Custos em $ por unidade.
-- Sabor = o creme que entra no lugar do creme comum ("cream", o tradicional),
-- na mesma quantidade; por ml de creme com sabor o cliente paga flavorPrice.
RecipeLogic.ACAI = table.freeze({
	sizes = {
		{
			id = "acai_150",
			cup = "cup_150",
			base = { acai = 110, cream = 30 },
			extrasMax = 20,
			price = 8,
		},
		{
			id = "acai_300",
			cup = "cup_300",
			base = { acai = 220, cream = 60 },
			extrasMax = 40,
			price = 14,
		},
		{
			id = "acai_400",
			cup = "cup_400",
			base = { acai = 290, cream = 80 },
			extrasMax = 60,
			price = 18,
		},
		{
			id = "acai_500",
			cup = "cup_500",
			base = { acai = 350, cream = 100 },
			extrasMax = 60,
			price = 22,
		},
		{
			id = "acai_700",
			cup = "cup_700",
			base = { acai = 500, cream = 140 },
			extrasMax = 80,
			price = 29,
		},
		{
			id = "acai_1000",
			cup = "cup_1000",
			base = { acai = 720, cream = 200 },
			extrasMax = 120,
			price = 40,
		},
		-- Produtos especiais: os complementos da receita já estão no preço,
		-- mais baratos que os avulsos (combo), para não inflar o ganho por minuto.
		{
			id = "acai_big_copao",
			cup = "cup_500",
			base = {
				acai = 330,
				cream = 90,
				banana = 20,
				granola = 20,
				milk_powder = 20,
				hazelnut = 20,
			},
			extrasMax = 20,
			price = 27,
		},
		{
			id = "acai_big_special",
			cup = "cup_400",
			base = { acai = 270, cream = 80, banana = 20, granola = 20, condensed = 20 },
			extrasMax = 20,
			price = 21,
		},
		{
			id = "acai_big_premium",
			cup = "cup_700",
			base = { acai = 480, cream = 140, strawberry = 30, milk_powder = 20, hazelnut = 30 },
			extrasMax = 40,
			price = 33,
		},
		{
			id = "acai_big_family",
			cup = "cup_1000",
			base = { acai = 700, cream = 200, granola = 40, banana = 40, condensed = 20 },
			extrasMax = 60,
			price = 45,
		},
		{
			id = "acai_big_shake",
			cup = "cup_500",
			base = { acai = 300, cream = 150, milk_powder = 20 },
			extrasMax = 20,
			price = 20,
		},
		{
			id = "acai_big_milkshake",
			cup = "cup_500",
			base = { acai = 100, cream = 340, milk_powder = 20, syrup = 20 },
			extrasMax = 20,
			price = 21,
		},
		{
			id = "acai_big_sundae",
			cup = "cup_300",
			base = { acai = 150, cream = 80, syrup = 20, peanut = 20 },
			extrasMax = 20,
			price = 15,
		},
	} :: { Size },
	ref = "acai_500", -- tamanho usado para explicar o rendimento
	flavorBase = "cream",
	flavors = {
		"cream",
		"cream_banana",
		"cream_strawberry",
		"cream_passion",
		"cream_cupuacu",
		"cream_milk",
		"cream_choco",
		"cream_pacoca",
		"cream_special",
	},
	flavorPrice = 0.02,
	extras = {
		granola = 0.04,
		banana = 0.03,
		condensed = 0.05,
		pacoca = 0.06,
		strawberry = 0.03,
		milk_powder = 0.05,
		peanut = 0.04,
		sprinkles = 0.04,
		cereal = 0.03,
		marshmallow = 0.04,
		gummies = 0.04,
		choco_balls = 0.05,
		hazelnut = 0.07,
		syrup = 0.03,
		syrup_strawberry = 0.03,
		syrup_caramel = 0.03,
		confetti = 0.05,
		rice_flakes = 0.03,
		color_cereal = 0.04,
	},
	extraPicks = 3, -- complementos diferentes num copo, se couberem
	extraPrice = 0.1, -- $ por grama de adicional cobrado do cliente
	cost = {
		acai = 0.018,
		cream = 0.02,
		cup_300 = 0.4,
		cup_500 = 0.5,
		cup_700 = 0.6,
		granola = 0.04,
		banana = 0.03,
		condensed = 0.05,
		pacoca = 0.06,
		cup_150 = 0.3,
		cup_400 = 0.45,
		cup_1000 = 0.8,
		cream_banana = 0.026,
		cream_strawberry = 0.026,
		cream_passion = 0.026,
		cream_cupuacu = 0.026,
		cream_milk = 0.026,
		cream_choco = 0.026,
		cream_pacoca = 0.026,
		cream_special = 0.034,
		strawberry = 0.03,
		milk_powder = 0.05,
		peanut = 0.04,
		sprinkles = 0.04,
		cereal = 0.03,
		marshmallow = 0.04,
		gummies = 0.04,
		choco_balls = 0.05,
		hazelnut = 0.07,
		syrup = 0.03,
		syrup_strawberry = 0.03,
		syrup_caramel = 0.03,
		confetti = 0.05,
		rice_flakes = 0.03,
		color_cereal = 0.04,
	},
})

-- Sorveteria: bolas em gramas, casquinha ou copinho, calda e coberturas.
RecipeLogic.ICECREAM = table.freeze({
	sizes = {
		{ id = "ice_cone1", cup = "cone", base = { icecream = 80 }, extrasMax = 20, price = 8 },
		{ id = "ice_cup2", cup = "icecup", base = { icecream = 160 }, extrasMax = 40, price = 13 },
		{
			id = "ice_sundae",
			cup = "icecup",
			base = { icecream = 220, syrup = 40 },
			extrasMax = 40,
			price = 19,
		},
	} :: { Size },
	extras = { syrup = 0.03, sprinkles = 0.04, nuts = 0.06 },
	removable = { syrup = true },
	extraPrice = 0.1,
	cost = {
		icecream = 0.02,
		cone = 0.15,
		icecup = 0.2,
		syrup = 0.03,
		sprinkles = 0.04,
		nuts = 0.06,
	},
})

-- Lanchonete: pão é a "embalagem" (sem pão não sai); fatias e unidades
-- contadas inteiras; folhas e molhos em gramas. Remoções sem desconto.
RecipeLogic.SNACK = table.freeze({
	sizes = {
		{
			id = "snack_burger",
			cup = "bun",
			base = { patty = 1, cheese = 1 },
			extrasMax = 60,
			price = 16,
		},
		{
			id = "snack_salad",
			cup = "bun",
			base = { patty = 1, cheese = 1, lettuce = 20, tomato = 30 },
			extrasMax = 60,
			price = 18,
		},
		{
			id = "snack_hotdog",
			cup = "hotdog_bun",
			base = { sausage = 1, sauce = 20 },
			extrasMax = 40,
			price = 10,
		},
	} :: { Size },
	extras = { bacon = 0.08, sauce = 0.02, potato = 0.04 },
	removable = { cheese = true, lettuce = true, tomato = true, sauce = true },
	extraPrice = 0.1,
	cost = {
		bun = 0.5,
		hotdog_bun = 0.4,
		patty = 2.5,
		cheese = 0.4,
		sausage = 1,
		lettuce = 0.01,
		tomato = 0.01,
		sauce = 0.02,
		bacon = 0.08,
		potato = 0.04,
	},
})

-- Restaurante (fogão de pratos): o prato é a "embalagem" (sem prato não
-- sai). Arroz, feijão, massa, molho e salada em gramas; bife e filé de frango
-- por unidade. Diretriz 2027-01-01: produção com receitas e ingredientes.
RecipeLogic.DISH = table.freeze({
	sizes = {
		{
			id = "dish_pf",
			cup = "plate",
			base = { rice = 150, beans = 100, beef = 1, greens = 40 },
			extrasMax = 40,
			price = 28,
		},
		{
			id = "dish_chicken",
			cup = "plate",
			base = { rice = 150, chicken = 1, greens = 60 },
			extrasMax = 40,
			price = 24,
		},
		{
			id = "dish_pasta",
			cup = "plate",
			base = { pasta = 220, sugo = 100 },
			extrasMax = 40,
			price = 20,
		},
	} :: { Size },
	extras = { farofa = 0.01, parmesan = 0.05 },
	removable = { beans = true, greens = true },
	extraPrice = 0.1,
	cost = {
		plate = 0.3,
		rice = 0.006,
		beans = 0.008,
		beef = 3,
		chicken = 2,
		pasta = 0.005,
		sugo = 0.01,
		greens = 0.012,
		farofa = 0.01,
		parmesan = 0.05,
	},
})

-- Cardápios por nome (Store.STATIONS[...].menu).
RecipeLogic.MENUS = table.freeze({
	acai = RecipeLogic.ACAI,
	icecream = RecipeLogic.ICECREAM,
	snack = RecipeLogic.SNACK,
	dish = RecipeLogic.DISH,
})

-- Porção de complemento num pedido (g).
RecipeLogic.EXTRA_GRAMS = 20

-- Unidade de medida de cada ingrediente; o que não está aqui é em gramas.
local UNITS: { [string]: string } = { acai = "ml", cream = "ml" }
for _, id in RecipeLogic.ACAI.flavors do
	UNITS[id] = "ml"
end
for _, menu in RecipeLogic.MENUS :: any do
	for _, s in menu.sizes do
		UNITS[s.cup] = "un"
	end
end
for _, id in { "patty", "cheese", "sausage", "beef", "chicken" } do
	UNITS[id] = "un"
end
function RecipeLogic.unitOf(key: string): string
	return UNITS[key] or "g"
end

-- Pedido em texto curto, para o desenho do copo (ver Build/CupBuild).
function RecipeLogic.code(order: Order): string
	local extras = {}
	for k in order.extras or {} do
		table.insert(extras, k)
	end
	table.sort(extras)
	return `{order.size}|{order.flavor or ""}|{table.concat(extras, ",")}`
end

-- Quantos copos de um tamanho a estação ainda monta (sem adicionais).
function RecipeLogic.servings(stock: Stock, menu: any, sizeId: string, flavor: string?): number
	local need = RecipeLogic.needs(menu, { size = sizeId, flavor = flavor })
	if not need then
		return 0
	end
	local n = math.huge
	for k, q in need do
		n = math.min(n, (stock[k] or 0) // q)
	end
	return if n == math.huge then 0 else n
end

local function sizeOf(menu: any, id: string): Size?
	for _, s in menu.sizes do
		if s.id == id then
			return s
		end
	end
	return nil
end

-- Quantidades que a montagem consome (sem baixar nada).
function RecipeLogic.needs(menu: any, order: Order): ({ [string]: number }?, string?)
	local size = sizeOf(menu, order.size)
	if not size then
		return nil, "bad_size"
	end
	local flavor = order.flavor
	if flavor and not (menu.flavors and table.find(menu.flavors, flavor)) then
		return nil, "bad_flavor"
	end
	local need: { [string]: number } = { [size.cup] = 1 }
	for k, q in size.base do
		if not (order.remove and order.remove[k]) then
			local key = if flavor and k == menu.flavorBase then flavor else k
			need[key] = (need[key] or 0) + q
		end
	end
	local extrasTotal = 0
	for k, g in order.extras or {} do
		if menu.extras[k] == nil or type(g) ~= "number" or g < 0 or g % 1 ~= 0 then
			return nil, "bad_extra"
		end
		extrasTotal += g
		need[k] = (need[k] or 0) + g
	end
	if extrasTotal > size.extrasMax then
		return nil, "too_much"
	end
	return need, nil
end

-- Confere sem baixar: o que falta (copo primeiro, para avisar antes de pagar).
function RecipeLogic.check(stock: Stock, menu: any, order: Order): (boolean, string?)
	local need, err = RecipeLogic.needs(menu, order)
	if not need then
		return false, err
	end
	local size = sizeOf(menu, order.size) :: Size
	if (stock[size.cup] or 0) < 1 then
		return false, "no_cup"
	end
	-- Ordem fixa: o motivo é sempre o mesmo para o mesmo estoque.
	local keys = {}
	for k in need do
		table.insert(keys, k)
	end
	table.sort(keys)
	for _, k in keys do
		if (stock[k] or 0) < need[k] then
			return false, `no_{k}`
		end
	end
	return true, nil
end

-- Preço oficial do pedido: tamanho + sabor + complementos.
function RecipeLogic.price(menu: any, order: Order): number
	local size = sizeOf(menu, order.size)
	if not size then
		return 0
	end
	local grams = 0
	for _, g in order.extras or {} do
		grams += g
	end
	local flavor = 0
	if order.flavor and order.flavor ~= menu.flavorBase then
		flavor = math.floor((size.base[menu.flavorBase] or 0) * menu.flavorPrice + 0.5)
	end
	return size.price + flavor + math.floor(grams * menu.extraPrice + 0.5)
end

-- Custo dos ingredientes do pedido.
function RecipeLogic.cost(menu: any, order: Order): number
	local cost = 0
	for k, q in RecipeLogic.needs(menu, order) or {} do
		cost += q * (menu.cost[k] or 0)
	end
	return math.floor(cost * 100 + 0.5) / 100
end

-- Quanto deste ingrediente vai num pedido, para explicar o rendimento:
-- (quantidade, tamanho) ou (quantidade, nil) numa porção de complemento.
function RecipeLogic.portion(menu: any, key: string): (number, string?)
	local ref = sizeOf(menu, menu.ref or "")
	local base = key
	if menu.flavors and table.find(menu.flavors, key) then
		base = menu.flavorBase
	end
	if ref and ref.base[base] then
		return ref.base[base], ref.id
	end
	for _, s in menu.sizes do
		if s.cup == key then
			return 1, s.id
		elseif s.base[base] then
			return s.base[base], s.id
		end
	end
	return RecipeLogic.EXTRA_GRAMS, nil
end

-- Faltou algo na hora de montar: o pedido mais parecido que ainda sai. Tenta
-- sem complementos, depois outro sabor, depois os tamanhos menores. allowed
-- diz o que está ligado no cardápio.
function RecipeLogic.substitute(
	stock: Stock,
	menu: any,
	order: Order,
	allowed: (string) -> boolean
): Order?
	local wanted = sizeOf(menu, order.size)
	if not wanted then
		return nil
	end
	local sizes: { any } = { wanted }
	for i = #menu.sizes, 1, -1 do
		local s = menu.sizes[i]
		if s.id ~= wanted.id and s.price <= wanted.price and allowed(s.id) then
			table.insert(sizes, s)
		end
	end
	local flavors: { any } = { order.flavor or menu.flavorBase or false }
	for _, f in menu.flavors or {} do
		if f ~= flavors[1] and allowed(f) then
			table.insert(flavors, f)
		end
	end
	for _, s in sizes do
		for _, f in flavors do
			local try: Order = { size = s.id, flavor = f or nil, remove = order.remove }
			if RecipeLogic.check(stock, menu, try) then
				return try
			end
		end
	end
	return nil
end

-- Monta (atômico). Devolve custo, preço e nil; ou nil, motivo, alternativa.
function RecipeLogic.assemble(stock: Stock, menu: any, order: Order): (any?, string?, string?)
	local ok, why = RecipeLogic.check(stock, menu, order)
	if not ok then
		-- Alternativa: o maior tamanho menor que ainda dá, sem adicionais.
		local alt: string? = nil
		for _, s in menu.sizes do
			if s.id ~= order.size and RecipeLogic.check(stock, menu, { size = s.id }) then
				local cur = sizeOf(menu, order.size)
				if not cur or s.price <= cur.price then
					alt = s.id
				end
			end
		end
		return nil, why, alt
	end
	local need = RecipeLogic.needs(menu, order) :: { [string]: number }
	local cost = 0
	for k, q in need do
		stock[k] -= q
		cost += q * (menu.cost[k] or 0)
	end
	local price = RecipeLogic.price(menu, order)
	return {
		cost = math.floor(cost * 100 + 0.5) / 100,
		price = price,
		margin = price - cost,
	},
		nil,
		nil
end

return RecipeLogic
