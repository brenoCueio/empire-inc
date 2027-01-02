--!strict
--[[
	Products: mercadorias do centro de distribuição (V0.3). Ver docs/V0.3_PLAN.md.

	- Vendidas em CAIXAS com quantidade fixa de unidades (unitsPerBox).
	- boxCost: preço tabelado da caixa no centro de distribuição (inteiro, $).
	- refPrice: preço de referência de UMA unidade na loja (margem ~30%).
	- display: onde a unidade fica exposta na loja (V0.3c).
	- Mercadoria nunca aparece no estoque só pela compra: ela chega pela doca
	  (entrega do fornecedor nesta etapa; picape na V0.3b).

	Todos os números ficam aqui para ajustar sem mexer em código.
]]

export type Category =
	"drinks"
	| "grocery"
	| "produce"
	| "frozen"
	| "cafe"
	| "meals"
	| "dairy"
	| "household"
	| "personal"
	| "pet"
	| "acai"
	| "icecream"
	| "snack"
	| "autoparts"
	| "fashion"
	| "jewelry"
	| "electronics"
	| "stationery"
	| "toys"
	| "pharmacy"
	| "bakery"
export type Display =
	"shelf"
	| "fridge"
	| "freezer"
	| "barista"
	| "bakery"
	| "kitchen"
	| "station"
	| "rack"
	| "jewel"
	| "demo"

export type Product = {
	id: string,
	category: Category,
	icon: string,
	unitsPerBox: number,
	boxCost: number,
	refPrice: number,
	display: Display,
	perishMinutes: number?,
	unlockLevel: number,
	-- Negócio que recebe a venda no relatório (padrão: varejo). Ver SEGMENTS.
	segment: string?,
	-- Preparado na hora no balcão (café): o atendimento demora mais.
	prep: boolean?,
	-- Prato do restaurante: o cliente come sentado numa mesa, se houver.
	dine: boolean?,
	-- Copo de açaí: senta se sobrar mesa; sem mesa leva na mão, sem reclamar.
	sit: boolean?,
	-- SKUs gerados por lote (ProductLots): família, marca e tamanho.
	lot: string?,
	family: string?,
	brand: string?,
	size: string?,
	-- Ingrediente de estação de receita: cada unidade vira `per` de `key`
	-- (ml, g ou copos) dentro da estação.
	ingredient: { key: string, per: number }?,
	-- Item montado por receita (não vem do fornecedor; vem da estação).
	recipe: string?,
	-- Roupa/calçado: o cliente experimenta no provador antes de pagar.
	fit: boolean?,
	-- Kit (joalheria): componentes expostos que saem juntos, uma vez cada.
	kit: { [string]: number }?,
	-- Eletrônicos: a mesa mostra um aparelho de demonstração; a venda tira
	-- uma unidade lacrada do depósito (e acessórios, se o cliente quiser).
	sealed: boolean?,
	addons: { string }?,
}

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local ProductLots = if script ~= nil
	then require(script.Parent.ProductLots)
	else (require :: any)("./ProductLots")

local Products = {}

-- Empresa da V0.3 (conta "business:minimarket" no livro-caixa).
Products.BUSINESS_ID = "minimarket"
Products.BUSINESS_KIND = "Minimarket"

-- Entrega do fornecedor: +15% e 5 minutos até a doca (GDD, "não punir ninguém").
Products.DELIVERY_MARKUP_BP = 1500 -- pontos-base (1500 = 15%)
Products.DELIVERY_SECONDS = 300
Products.MAX_ORDER_BOXES = 48
Products.MAX_PENDING_LOTS = 8

-- Item de construção exigido para receber mercadoria: porta de garagem
-- industrial (na parede) com área de recebimento por dentro. A plataforma
-- antiga ("loading_dock") continua valendo para quem já construiu.
Products.DOCK_ITEM = "dock_door"
Products.DOCK_ITEMS = table.freeze({ dock_door = true, loading_dock = true })
-- Distância máxima (studs) do jogador até o item para pegar/guardar/repor.
Products.REACH = 12
-- Capacidade de armazenamento (caixas) de cada item de construção.
Products.STORAGE = table.freeze({
	pallet_rack = 24,
	pallet = 6,
})

Products.CATEGORIES = table.freeze({
	"drinks",
	"dairy",
	"grocery",
	"produce",
	"frozen",
	"household",
	"personal",
	"pet",
	"cafe",
	"meals",
	"acai",
	"icecream",
	"snack",
	"autoparts",
	"fashion",
	"jewelry",
	"electronics",
	"stationery",
	"toys",
	"pharmacy",
	"bakery",
})

-- Negócios que dividem o mesmo terreno e o mesmo saldo, cada um com seu
-- relatório (business:<id> no livro-caixa). Produto sem segment = varejo.
Products.SEGMENTS = table.freeze({
	retail = "minimarket",
	cafe = "cafe",
	restaurant = "restaurant",
	bank = "bank",
	acai = "acai",
	icecream = "icecream",
	snack = "snack",
	workshop = "workshop",
	fashion = "fashion",
	jewelry = "jewelry",
	electronics = "electronics",
	bakery = "bakery",
})

Products.LIST = table.freeze({
	-- Bebidas
	{
		id = "soda_can",
		category = "drinks",
		icon = "🥤",
		unitsPerBox = 12,
		boxCost = 50,
		refPrice = 6,
		display = "fridge",
		unlockLevel = 1,
	},
	{
		id = "water_bottle",
		category = "drinks",
		icon = "💧",
		unitsPerBox = 12,
		boxCost = 25,
		refPrice = 3,
		display = "fridge",
		unlockLevel = 1,
	},
	{
		id = "juice_box",
		category = "drinks",
		icon = "🧃",
		unitsPerBox = 12,
		boxCost = 67,
		refPrice = 8,
		display = "fridge",
		unlockLevel = 1,
	},
	-- Mercearia
	{
		id = "rice_bag",
		category = "grocery",
		icon = "🍚",
		unitsPerBox = 10,
		boxCost = 175,
		refPrice = 25,
		display = "shelf",
		unlockLevel = 1,
	},
	{
		id = "pasta",
		category = "grocery",
		icon = "🍝",
		unitsPerBox = 20,
		boxCost = 84,
		refPrice = 6,
		display = "shelf",
		unlockLevel = 1,
	},
	{
		id = "cookies",
		category = "grocery",
		icon = "🍪",
		unitsPerBox = 24,
		boxCost = 84,
		refPrice = 5,
		display = "shelf",
		unlockLevel = 1,
	},
	-- Hortifrúti (estraga: V0.3c)
	{
		id = "bananas",
		category = "produce",
		icon = "🍌",
		unitsPerBox = 20,
		boxCost = 56,
		refPrice = 4,
		display = "shelf",
		perishMinutes = 10,
		unlockLevel = 1,
	},
	{
		id = "apples",
		category = "produce",
		icon = "🍎",
		unitsPerBox = 20,
		boxCost = 42,
		refPrice = 3,
		display = "shelf",
		perishMinutes = 10,
		unlockLevel = 1,
	},
	{
		id = "tomatoes",
		category = "produce",
		icon = "🍅",
		unitsPerBox = 20,
		boxCost = 70,
		refPrice = 5,
		display = "shelf",
		perishMinutes = 10,
		unlockLevel = 1,
	},
	-- Congelados
	{
		id = "ice_cream",
		category = "frozen",
		icon = "🍨",
		unitsPerBox = 8,
		boxCost = 101,
		refPrice = 18,
		display = "freezer",
		unlockLevel = 1,
	},
	{
		id = "frozen_pizza",
		category = "frozen",
		icon = "🍕",
		unitsPerBox = 8,
		boxCost = 134,
		refPrice = 24,
		display = "freezer",
		unlockLevel = 1,
	},
	{
		id = "frozen_fries",
		category = "frozen",
		icon = "🍟",
		unitsPerBox = 10,
		boxCost = 98,
		refPrice = 14,
		display = "freezer",
		unlockLevel = 1,
	},
	-- Restaurante (segmento próprio): kits de porções preparadas no fogão.
	-- O cliente pede no balcão, espera o preparo e come numa mesa do salão.
	{
		id = "meal_pf",
		category = "meals",
		icon = "🍛",
		unitsPerBox = 10,
		boxCost = 150,
		refPrice = 22,
		display = "kitchen",
		segment = "restaurant",
		prep = true,
		dine = true,
		perishMinutes = 20,
		unlockLevel = 1,
	},
	{
		id = "meal_burger",
		category = "meals",
		icon = "🍔",
		unitsPerBox = 10,
		boxCost = 180,
		refPrice = 26,
		display = "kitchen",
		segment = "restaurant",
		prep = true,
		dine = true,
		perishMinutes = 20,
		unlockLevel = 1,
	},
	{
		id = "meal_pasta",
		category = "meals",
		icon = "🍝",
		unitsPerBox = 10,
		boxCost = 140,
		refPrice = 20,
		display = "kitchen",
		segment = "restaurant",
		prep = true,
		dine = true,
		perishMinutes = 20,
		unlockLevel = 1,
	},
	{
		id = "meal_salad",
		category = "meals",
		icon = "🥗",
		unitsPerBox = 10,
		boxCost = 112,
		refPrice = 16,
		display = "kitchen",
		segment = "restaurant",
		prep = true,
		dine = true,
		perishMinutes = 15,
		unlockLevel = 1,
	},
	-- Cafeteria (segmento próprio): doses de café e salgados de vitrine.
	{
		id = "espresso",
		category = "cafe",
		icon = "☕",
		unitsPerBox = 40,
		boxCost = 96,
		refPrice = 4,
		display = "barista",
		segment = "cafe",
		prep = true,
		unlockLevel = 1,
	},
	{
		id = "cappuccino",
		category = "cafe",
		icon = "☕",
		unitsPerBox = 30,
		boxCost = 117,
		refPrice = 6,
		display = "barista",
		segment = "cafe",
		prep = true,
		unlockLevel = 1,
	},
	{
		id = "cheese_bread",
		category = "cafe",
		icon = "🧀",
		unitsPerBox = 24,
		boxCost = 50,
		refPrice = 3,
		display = "bakery",
		segment = "cafe",
		perishMinutes = 15,
		unlockLevel = 1,
	},
	{
		id = "croissant",
		category = "cafe",
		icon = "🥐",
		unitsPerBox = 12,
		boxCost = 42,
		refPrice = 5,
		display = "bakery",
		segment = "cafe",
		perishMinutes = 15,
		unlockLevel = 1,
	},
	-- Açaiteria (segmento próprio): ingredientes para a estação de açaí.
	-- Custo por ml/g/copo bate com RecipeLogic.ACAI.cost.
	{
		id = "acai_pulp",
		category = "acai",
		icon = "🍇",
		unitsPerBox = 10,
		boxCost = 180,
		refPrice = 24,
		display = "station",
		segment = "acai",
		ingredient = { key = "acai", per = 1000 },
		unlockLevel = 1,
	},
	{
		id = "acai_cream",
		category = "acai",
		icon = "🥛",
		unitsPerBox = 10,
		boxCost = 100,
		refPrice = 13,
		display = "station",
		segment = "acai",
		ingredient = { key = "cream", per = 500 },
		unlockLevel = 1,
	},
	{
		id = "acai_cup_300",
		category = "acai",
		icon = "🥤",
		unitsPerBox = 8,
		boxCost = 80,
		refPrice = 13,
		display = "station",
		segment = "acai",
		ingredient = { key = "cup_300", per = 25 },
		unlockLevel = 1,
	},
	{
		id = "acai_cup_500",
		category = "acai",
		icon = "🥤",
		unitsPerBox = 8,
		boxCost = 100,
		refPrice = 16,
		display = "station",
		segment = "acai",
		ingredient = { key = "cup_500", per = 25 },
		unlockLevel = 1,
	},
	{
		id = "acai_cup_700",
		category = "acai",
		icon = "🥤",
		unitsPerBox = 8,
		boxCost = 120,
		refPrice = 20,
		display = "station",
		segment = "acai",
		ingredient = { key = "cup_700", per = 25 },
		unlockLevel = 1,
	},
	{
		id = "acai_granola",
		category = "acai",
		icon = "🥣",
		unitsPerBox = 10,
		boxCost = 200,
		refPrice = 26,
		display = "station",
		segment = "acai",
		ingredient = { key = "granola", per = 500 },
		unlockLevel = 1,
	},
	{
		id = "acai_banana",
		category = "acai",
		icon = "🍌",
		unitsPerBox = 10,
		boxCost = 150,
		refPrice = 20,
		display = "station",
		segment = "acai",
		ingredient = { key = "banana", per = 500 },
		perishMinutes = 30,
		unlockLevel = 1,
	},
	{
		id = "acai_condensed",
		category = "acai",
		icon = "🍯",
		unitsPerBox = 10,
		boxCost = 200,
		refPrice = 26,
		display = "station",
		segment = "acai",
		ingredient = { key = "condensed", per = 400 },
		unlockLevel = 1,
	},
	{
		id = "acai_pacoca",
		category = "acai",
		icon = "🥜",
		unitsPerBox = 10,
		boxCost = 240,
		refPrice = 31,
		display = "station",
		segment = "acai",
		ingredient = { key = "pacoca", per = 400 },
		unlockLevel = 1,
	},
} :: { Product })

-- Itens montados por receita na estação (fora da lista do fornecedor).
-- Preço base = tamanho do cardápio (RecipeLogic); adicionais somam na hora.
Products.RECIPES = table.freeze({
	{
		id = "acai_300",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 14,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_500",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 22,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_700",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 29,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "ice_cone1",
		category = "icecream",
		icon = "🍦",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 8,
		display = "station",
		segment = "icecream",
		prep = true,
		recipe = "icecream",
		unlockLevel = 1,
	},
	{
		id = "ice_cup2",
		category = "icecream",
		icon = "🍨",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 13,
		display = "station",
		segment = "icecream",
		prep = true,
		recipe = "icecream",
		unlockLevel = 1,
	},
	{
		id = "ice_sundae",
		category = "icecream",
		icon = "🍨",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 19,
		display = "station",
		segment = "icecream",
		prep = true,
		recipe = "icecream",
		unlockLevel = 1,
	},
	{
		id = "snack_burger",
		category = "snack",
		icon = "🍔",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 16,
		display = "station",
		segment = "snack",
		prep = true,
		dine = true,
		recipe = "snack",
		unlockLevel = 1,
	},
	{
		id = "snack_salad",
		category = "snack",
		icon = "🍔",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 18,
		display = "station",
		segment = "snack",
		prep = true,
		dine = true,
		recipe = "snack",
		unlockLevel = 1,
	},
	{
		id = "snack_hotdog",
		category = "snack",
		icon = "🌭",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 10,
		display = "station",
		segment = "snack",
		prep = true,
		recipe = "snack",
		unlockLevel = 1,
	},
	{
		id = "dish_pf",
		category = "meals",
		icon = "🍛",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 28,
		display = "station",
		segment = "restaurant",
		prep = true,
		dine = true,
		recipe = "dish",
		unlockLevel = 1,
	},
	{
		id = "dish_chicken",
		category = "meals",
		icon = "🍗",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 24,
		display = "station",
		segment = "restaurant",
		prep = true,
		dine = true,
		recipe = "dish",
		unlockLevel = 1,
	},
	{
		id = "dish_pasta",
		category = "meals",
		icon = "🍝",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 20,
		display = "station",
		segment = "restaurant",
		prep = true,
		dine = true,
		recipe = "dish",
		unlockLevel = 1,
	},
	{
		id = "acai_150",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 8,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_400",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 18,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_1000",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 40,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	-- Big na Festa: balde lacrado de 10 litros, vendido no freezer. Custa o
	-- mesmo que 10 litros de polpa e embalagem; margem baixa e um por cliente.
	{
		id = "acai_party_bucket",
		category = "acai",
		icon = "🧊",
		unitsPerBox = 2,
		boxCost = 370,
		refPrice = 205,
		display = "freezer",
		segment = "acai",
		most = 1,
		unlockLevel = 3,
	},
	{
		id = "acai_big_copao",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 27,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_big_special",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 21,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_big_premium",
		category = "acai",
		icon = "🍧",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 33,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_big_family",
		category = "acai",
		icon = "🍨",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 45,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_big_shake",
		category = "acai",
		icon = "🥤",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 20,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_big_milkshake",
		category = "acai",
		icon = "🥤",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 21,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
	{
		id = "acai_big_sundae",
		category = "acai",
		icon = "🍨",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 15,
		display = "station",
		segment = "acai",
		prep = true,
		sit = true,
		recipe = "acai",
		unlockLevel = 1,
	},
} :: { Product })

-- Sorveteria e lanchonete: ingredientes das estações de receita, gerados a
-- partir de uma tabela (custo por g/un. bate com RecipeLogic.*.cost).
do
	local list = table.clone(Products.LIST) :: { Product }
	local rows = {
		-- id, categoria, ícone, unidades/caixa, custo da caixa, preço ref., chave, por unidade
		{ "ice_tub", "icecream", "🍨", 4, 400, 130, "icecream", 5000 },
		{ "ice_cones", "icecream", "🍦", 10, 75, 10, "cone", 50 },
		{ "ice_cups", "icecream", "🥤", 10, 100, 13, "icecup", 50 },
		{ "ice_syrup", "icecream", "🍫", 6, 180, 39, "syrup", 1000 },
		{ "ice_sprinkles", "icecream", "🍬", 10, 200, 26, "sprinkles", 500 },
		{ "ice_nuts", "icecream", "🥜", 10, 300, 39, "nuts", 500 },
		{ "snack_buns", "snack", "🍞", 10, 60, 8, "bun", 12 },
		{ "snack_hotdog_buns", "snack", "🥖", 10, 40, 6, "hotdog_bun", 10 },
		{ "snack_patties", "snack", "🥩", 8, 200, 33, "patty", 10 },
		{ "snack_cheese", "snack", "🧀", 10, 80, 11, "cheese", 20 },
		{ "snack_sausages", "snack", "🌭", 10, 100, 13, "sausage", 10 },
		{ "snack_lettuce", "snack", "🥬", 10, 50, 7, "lettuce", 500 },
		{ "snack_tomato", "snack", "🍅", 10, 100, 13, "tomato", 1000 },
		{ "snack_sauce", "snack", "🥫", 6, 120, 26, "sauce", 1000 },
		{ "snack_bacon", "snack", "🥓", 8, 320, 52, "bacon", 500 },
		{ "snack_potato", "snack", "🍟", 10, 200, 26, "potato", 500 },
		-- Restaurante (categoria "meals", negócio restaurante)
		{ "dish_plates", "meals", "🍽", 10, 150, 20, "plate", 50 },
		{ "dish_rice", "meals", "🍚", 10, 300, 39, "rice", 5000 },
		{ "dish_beans", "meals", "🍲", 10, 160, 21, "beans", 2000 },
		{ "dish_beef", "meals", "🥩", 8, 240, 39, "beef", 10 },
		{ "dish_chicken_fillet", "meals", "🍗", 8, 160, 26, "chicken", 10 },
		{ "dish_pasta_pack", "meals", "🍝", 10, 100, 13, "pasta", 2000 },
		{ "dish_sugo", "meals", "🥫", 6, 60, 13, "sugo", 1000 },
		{ "dish_greens", "meals", "🥬", 10, 60, 8, "greens", 500 },
		{ "dish_farofa", "meals", "🥣", 10, 50, 7, "farofa", 500 },
		{ "dish_parmesan", "meals", "🧀", 10, 125, 16, "parmesan", 250 },
		-- Açaiteria completa: copos, cremes com sabor e complementos
		{ "acai_cup_150", "acai", "🥤", 8, 60, 10, "cup_150", 25 },
		{ "acai_cup_400", "acai", "🥤", 8, 90, 15, "cup_400", 25 },
		{ "acai_cup_1000", "acai", "🥤", 8, 160, 26, "cup_1000", 25 },
		{ "acai_cream_banana", "acai", "🍌", 10, 130, 17, "cream_banana", 500 },
		{ "acai_cream_strawberry", "acai", "🍓", 10, 130, 17, "cream_strawberry", 500 },
		{ "acai_cream_passion", "acai", "🍋", 10, 130, 17, "cream_passion", 500 },
		{ "acai_cream_cupuacu", "acai", "🥥", 10, 130, 17, "cream_cupuacu", 500 },
		{ "acai_cream_milk", "acai", "🥛", 10, 130, 17, "cream_milk", 500 },
		{ "acai_cream_choco", "acai", "🍫", 10, 130, 17, "cream_choco", 500 },
		{ "acai_cream_pacoca", "acai", "🥜", 10, 130, 17, "cream_pacoca", 500 },
		{ "acai_cream_special", "acai", "🍨", 10, 170, 22, "cream_special", 500 },
		{ "acai_strawberry", "acai", "🍓", 10, 150, 20, "strawberry", 500 },
		{ "acai_milk_powder", "acai", "🥛", 10, 250, 33, "milk_powder", 500 },
		{ "acai_peanut", "acai", "🥜", 10, 200, 26, "peanut", 500 },
		{ "acai_cereal", "acai", "🥣", 10, 150, 20, "cereal", 500 },
		{ "acai_marshmallow", "acai", "🍡", 10, 200, 26, "marshmallow", 500 },
		{ "acai_gummies", "acai", "🍬", 10, 200, 26, "gummies", 500 },
		{ "acai_choco_balls", "acai", "🍫", 10, 250, 33, "choco_balls", 500 },
		{ "acai_hazelnut", "acai", "🌰", 10, 350, 46, "hazelnut", 500 },
		{ "acai_syrup_strawberry", "acai", "🍓", 6, 180, 39, "syrup_strawberry", 1000 },
		{ "acai_syrup_caramel", "acai", "🍯", 6, 180, 39, "syrup_caramel", 1000 },
		{ "acai_confetti", "acai", "🍬", 10, 250, 33, "confetti", 500 },
		{ "acai_rice_flakes", "acai", "🍚", 10, 150, 20, "rice_flakes", 500 },
		{ "acai_color_cereal", "acai", "🥣", 10, 200, 26, "color_cereal", 500 },
	}
	for _, r in rows do
		table.insert(
			list,
			{
				id = r[1],
				category = r[2],
				icon = r[3],
				unitsPerBox = r[4],
				boxCost = r[5],
				refPrice = r[6],
				display = "station",
				segment = if r[2] == "meals" then "restaurant" else r[2],
				ingredient = { key = r[7], per = r[8] },
				unlockLevel = 1,
			} :: any
		)
	end
	Products.LIST = table.freeze(list)
end

-- Autopeças: usadas nas ordens de serviço da oficina (WorkshopLogic) e
-- vendáveis avulsas na prateleira. Relatório do negócio "Oficina".
do
	local list = table.clone(Products.LIST) :: { Product }
	for _, r in
		{
			{ "part_oil", "🧴", 6, 300, 65 },
			{ "part_oil_filter", "🔩", 10, 250, 33 },
			{ "part_brake_pads", "🛑", 6, 480, 105 },
			{ "part_tire", "⚫", 4, 1200, 390 },
			{ "part_battery", "🔋", 2, 640, 420 },
			{ "part_wiper", "🧽", 10, 200, 26 },
		}
	do
		table.insert(
			list,
			{
				id = r[1],
				category = "autoparts",
				icon = r[2],
				unitsPerBox = r[3],
				boxCost = r[4],
				refPrice = r[5],
				display = "shelf",
				segment = "workshop",
				unlockLevel = 1,
			} :: any
		)
	end
	Products.LIST = table.freeze(list)
end

-- Moda: modelo × tamanho (cada tamanho é um SKU; falta de tamanho é falta).
do
	local list = table.clone(Products.LIST) :: { Product }
	for _, m in
		{
			{ "tshirt", "👕", 12, 240, 26, { "p", "m", "g" } },
			{ "jeans", "👖", 8, 400, 65, { "p", "m", "g" } },
			{ "dress", "👗", 6, 420, 90, { "p", "m", "g" } },
			{ "sneakers", "👟", 6, 720, 155, { "38", "40", "42" } },
		} :: { any }
	do
		for _, size in m[6] do
			table.insert(
				list,
				{
					id = `fashion_{m[1]}_{size}`,
					category = "fashion",
					icon = m[2],
					unitsPerBox = m[3],
					boxCost = m[4],
					refPrice = m[5],
					display = "rack",
					segment = "fashion",
					fit = true,
					size = size,
					family = m[1],
					unlockLevel = 1,
				} :: any
			)
		end
	end
	Products.LIST = table.freeze(list)
end

-- Joalheria: peças nas vitrines (avulsas) e embalagem de presente.
do
	local list = table.clone(Products.LIST) :: { Product }
	for _, r in
		{
			{ "jewel_chain", "📿", 6, 540, 120 },
			{ "jewel_pendant", "💎", 6, 360, 80 },
			{ "jewel_earrings", "✨", 6, 450, 100 },
			{ "jewel_ring", "💍", 6, 600, 130 },
			{ "jewel_watch", "⌚", 4, 1200, 390 },
			{ "jewel_giftbox", "🎁", 20, 80, 5 },
		} :: { any }
	do
		table.insert(
			list,
			{
				id = r[1],
				category = "jewelry",
				icon = r[2],
				unitsPerBox = r[3],
				boxCost = r[4],
				refPrice = r[5],
				display = "jewel",
				segment = "jewelry",
				unlockLevel = 1,
			} :: any
		)
	end
	Products.LIST = table.freeze(list)
end

-- Eletrônicos e acessórios (lacrados no depósito; um aparelho na mesa).
do
	local list = table.clone(Products.LIST) :: { Product }
	for _, r in
		{
			{ "elec_phone_a", "📱", 4, 3200, 1050, "demo", true },
			{ "elec_phone_b", "📱", 4, 5600, 1850, "demo", true },
			{ "elec_tablet", "📱", 4, 4000, 1300, "demo", true },
			{ "elec_headphones", "🎧", 6, 1200, 260, "demo", true },
			{ "acc_film", "📄", 20, 300, 20, "shelf", false },
			{ "acc_case", "📦", 20, 500, 33, "shelf", false },
		} :: { any }
	do
		table.insert(
			list,
			{
				id = r[1],
				category = "electronics",
				icon = r[2],
				unitsPerBox = r[3],
				boxCost = r[4],
				refPrice = r[5],
				display = r[6],
				segment = "electronics",
				sealed = if r[7] then true else nil,
				addons = if r[7] and r[1] ~= "elec_headphones"
					then { "acc_film", "acc_case" }
					else nil,
				unlockLevel = 1,
			} :: any
		)
	end
	Products.LIST = table.freeze(list)
end

-- Kits montados no balcão com peças das vitrines (não vêm do fornecedor).
Products.KITS = table.freeze({
	{
		id = "kit_gift",
		category = "jewelry",
		icon = "🎁",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 310,
		display = "jewel",
		segment = "jewelry",
		kit = { jewel_chain = 1, jewel_pendant = 1, jewel_earrings = 1, jewel_giftbox = 1 },
		unlockLevel = 1,
	},
	{
		id = "kit_watch",
		category = "jewelry",
		icon = "⌚",
		unitsPerBox = 1,
		boxCost = 0,
		refPrice = 405,
		display = "jewel",
		segment = "jewelry",
		kit = { jewel_watch = 1, jewel_giftbox = 1 },
		unlockLevel = 1,
	},
} :: { Product })

-- Padaria própria (Config/Bakery): ingredientes do forno e o que sai dele. O
-- pronto também vem do fornecedor, mais caro; assar em casa é a vantagem.
do
	local list = table.clone(Products.LIST) :: { Product }
	for _, r in
		{
			-- id, ícone, unidades/caixa, custo da caixa, preço ref., por unidade (g/un.)
			{ "bk_flour", "🌾", 4, 120, 39, 5000 },
			{ "bk_yeast", "🍶", 10, 30, 4, 100 },
			{ "bk_butter", "🧈", 10, 100, 13, 500 },
			{ "bk_egg", "🍳", 6, 63, 14, 30 },
			{ "bk_sugar", "🍚", 10, 40, 5, 500 },
			{ "bk_starch", "🌾", 10, 80, 10, 1000 },
			{ "bk_chocolate", "🍫", 10, 150, 20, 500 },
		} :: { any }
	do
		table.insert(
			list,
			{
				id = r[1],
				category = "bakery",
				icon = r[2],
				unitsPerBox = r[3],
				boxCost = r[4],
				refPrice = r[5],
				display = "station",
				segment = "bakery",
				ingredient = { key = r[1], per = r[6] },
				unlockLevel = 1,
			} :: any
		)
	end
	for _, r in
		{
			-- id, ícone, unidades/caixa (= fornada), custo da caixa, preço, minutos
			{ "bake_roll", "🍞", 24, 34, 2, 15 },
			{ "bake_baguette", "🥖", 12, 50, 6, 15 },
			{ "bake_sausage_roll", "🌭", 12, 50, 6, 15 },
			{ "bake_sweet_roll", "🍩", 12, 42, 5, 15 },
			{ "bake_cookie", "🍪", 24, 67, 4, 30 },
			{ "bake_cake", "🎂", 6, 100, 24, 20 },
		} :: { any }
	do
		table.insert(
			list,
			{
				id = r[1],
				category = "bakery",
				icon = r[2],
				unitsPerBox = r[3],
				boxCost = r[4],
				refPrice = r[5],
				display = "bakery",
				segment = "bakery",
				perishMinutes = r[6],
				unlockLevel = 1,
			} :: any
		)
	end
	Products.LIST = table.freeze(list)
end

-- Lotes de SKUs (família × tamanho × marca), depois dos produtos base.
do
	local list = table.clone(Products.LIST) :: { Product }
	for _, p in ProductLots.expand() do
		table.insert(list, p :: Product)
	end
	Products.LIST = table.freeze(list)
end

local byId: { [string]: Product } = {}
for _, p in Products.LIST do
	byId[p.id] = p
end
for _, p in Products.RECIPES do
	byId[p.id] = p
end
for _, p in Products.KITS do
	byId[p.id] = p
end

-- Ingrediente (produto) que abastece uma chave da estação (ex.: "acai").
local byIngredient: { [string]: Product } = {}
for _, p in Products.LIST do
	if p.ingredient then
		byIngredient[p.ingredient.key] = p
	end
end
function Products.ingredientFor(key: string): Product?
	return byIngredient[key]
end

function Products.get(id: string): Product?
	return byId[id]
end

-- Negócio que paga a compra e recebe a venda deste produto (relatórios).
function Products.businessOf(id: string): string
	local p = byId[id]
	return Products.SEGMENTS[(p and p.segment) or "retail"] or Products.BUSINESS_ID
end

return table.freeze(Products)
