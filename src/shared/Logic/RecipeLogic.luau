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
export type Order = { size: string, extras: { [string]: number }?, remove: { [string]: boolean }? }

-- Açaí no copo (ml de açaí e creme; complementos em g). Custos em $ por unidade.
RecipeLogic.ACAI = table.freeze({
	sizes = {
		{
			id = "acai_300",
			cup = "cup_300",
			base = { acai = 220, cream = 60 },
			extrasMax = 40,
			price = 14,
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
	} :: { Size },
	extras = { granola = 0.04, banana = 0.03, condensed = 0.05, pacoca = 0.06 },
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

-- Quantos copos de um tamanho a estação ainda monta (sem adicionais).
function RecipeLogic.servings(stock: Stock, menu: any, sizeId: string): number
	local need = RecipeLogic.needs(menu, { size = sizeId })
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
	local need: { [string]: number } = { [size.cup] = 1 }
	for k, q in size.base do
		if not (order.remove and order.remove[k]) then
			need[k] = (need[k] or 0) + q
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
	local extrasG = 0
	for k, q in need do
		stock[k] -= q
		cost += q * (menu.cost[k] or 0)
		if menu.extras[k] then
			extrasG += q
		end
	end
	local size = sizeOf(menu, order.size) :: Size
	local price = size.price + math.floor(extrasG * menu.extraPrice + 0.5)
	return {
		cost = math.floor(cost * 100 + 0.5) / 100,
		price = price,
		margin = price - cost,
	},
		nil,
		nil
end

return RecipeLogic
