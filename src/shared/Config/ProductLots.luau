--!strict
--[[
	ProductLots: lotes de SKUs gerados por família × tamanho × marca.

	Cada combinação é um SKU com identidade comercial real (volume, embalagem
	ou marca diferentes mudam preço, caixa e exposição). Marcas são fictícias.
	O nome sai de "family.<id>" (pt-br/en) + marca + tamanho, então um lote
	novo só precisa da família traduzida.

	Preço: base é o preço de uma unidade do tamanho de referência (mult 1) na
	marca padrão (factor 1). A caixa custa 70% da venda (margem 30%).
	ProductLots.validate confere o lote inteiro (rodado nos testes e no CI).
]]

local ProductLots = {}

export type Size = { key: string, label: string, mult: number, units: number? }
export type Brand = { key: string, label: string, factor: number }
export type Family = {
	family: string,
	category: string,
	display: string,
	icon: string,
	units: number,
	base: number,
	sizes: { Size },
	brands: { Brand },
	perishMinutes: number?,
	unlockLevel: number?,
	segment: string?,
}
export type Lot = { id: string, families: { Family } }

ProductLots.MARGIN = 0.30

-- Marcas fictícias (nomes inventados; não usar marcas reais).
local B = {
	lumare = { key = "lumare", label = "Lumarê", factor = 1 },
	bravana = { key = "bravana", label = "Bravana", factor = 1.25 },
	celia = { key = "celia", label = "Dona Célia", factor = 1.15 },
	quintal = { key = "quintal", label = "Quintalzinho", factor = 0.85 },
	pratavio = { key = "pratavio", label = "Pratávio", factor = 0.9 },
	brisamar = { key = "brisamar", label = "Brisamar", factor = 1.1 },
	nortense = { key = "nortense", label = "Nortense", factor = 1 },
	ocaviva = { key = "ocaviva", label = "Oca Viva", factor = 1.3 },
	limpax = { key = "limpax", label = "Limpáx", factor = 1 },
	aurel = { key = "aurel", label = "Aurel", factor = 1.35 },
	brisol = { key = "brisol", label = "Brisol", factor = 0.85 },
	petuxa = { key = "petuxa", label = "Petuxa", factor = 1.1 },
	fornalha = { key = "fornalha", label = "Fornalha", factor = 1.15 },
	escriba = { key = "escriba", label = "Escriba", factor = 1 },
	traco = { key = "traco", label = "Traço", factor = 0.9 },
	brincalar = { key = "brincalar", label = "Brincalar", factor = 1.1 },
	ludo = { key = "ludo", label = "Ludo & Cia", factor = 1 },
	vitalis = { key = "vitalis", label = "Vitális", factor = 1.2 },
	farmavida = { key = "farmavida", label = "FarmaVida", factor = 1 },
}

local function sizes(list: { { any } }): { Size }
	local out = {}
	for _, s in list do
		table.insert(out, { key = s[1], label = s[2], mult = s[3], units = s[4] })
	end
	return out
end

-- Família compacta: (id, categoria, expositor, ícone, unidades, preço base,
-- tamanhos, marcas, perecível em minutos).
local function fam(
	family: string,
	category: string,
	display: string,
	icon: string,
	units: number,
	base: number,
	sz: { { any } },
	brands: { Brand },
	perish: number?
): Family
	return {
		family = family,
		category = category,
		display = display,
		icon = icon,
		units = units,
		base = base,
		sizes = sizes(sz),
		brands = brands,
		perishMinutes = perish,
	}
end

ProductLots.LOTS = table.freeze({
	{
		id = "L01",
		families = {
			-- Bebidas (geladeira)
			{
				family = "mineral",
				category = "drinks",
				display = "fridge",
				icon = "💧",
				units = 12,
				base = 3,
				sizes = sizes({
					{ "500ml", "500 ml", 1 },
					{ "1l5", "1,5 L", 2, 6 },
					{ "5l", "5 L", 4.5, 4 },
				}),
				brands = { B.lumare, B.brisamar, B.quintal },
			},
			{
				family = "sparkling",
				category = "drinks",
				display = "fridge",
				icon = "💧",
				units = 12,
				base = 4,
				sizes = sizes({ { "500ml", "500 ml", 1 }, { "1l5", "1,5 L", 2, 6 } }),
				brands = { B.lumare, B.brisamar },
			},
			{
				family = "cola",
				category = "drinks",
				display = "fridge",
				icon = "🥤",
				units = 12,
				base = 6,
				sizes = sizes({
					{ "lata", "350 ml", 1 },
					{ "600ml", "600 ml", 1.5 },
					{ "2l", "2 L", 2.5, 6 },
				}),
				brands = { B.bravana, B.nortense, B.quintal },
			},
			{
				family = "guarana",
				category = "drinks",
				display = "fridge",
				icon = "🥤",
				units = 12,
				base = 5,
				sizes = sizes({ { "lata", "350 ml", 1 }, { "2l", "2 L", 2.4, 6 } }),
				brands = { B.ocaviva, B.nortense, B.quintal },
			},
			{
				family = "orange_juice",
				category = "drinks",
				display = "fridge",
				icon = "🧃",
				units = 12,
				base = 4,
				sizes = sizes({ { "200ml", "200 ml", 1, 24 }, { "1l", "1 L", 3.5 } }),
				brands = { B.celia, B.ocaviva, B.quintal },
			},
			{
				family = "grape_juice",
				category = "drinks",
				display = "fridge",
				icon = "🧃",
				units = 12,
				base = 5,
				sizes = sizes({ { "200ml", "200 ml", 1, 24 }, { "1l", "1 L", 3.5 } }),
				brands = { B.celia, B.pratavio },
			},
			{
				family = "iced_tea",
				category = "drinks",
				display = "fridge",
				icon = "🍵",
				units = 12,
				base = 5,
				sizes = sizes({ { "lata", "350 ml", 1 }, { "1l5", "1,5 L", 2.6, 6 } }),
				brands = { B.brisamar, B.nortense },
			},
			{
				family = "energy",
				category = "drinks",
				display = "fridge",
				icon = "⚡",
				units = 12,
				base = 9,
				sizes = sizes({ { "lata", "250 ml", 1 }, { "473ml", "473 ml", 1.6 } }),
				brands = { B.bravana, B.ocaviva },
			},
			{
				family = "yogurt",
				category = "drinks",
				display = "fridge",
				icon = "🥛",
				units = 12,
				base = 4,
				sizes = sizes({ { "170g", "170 g", 1, 24 }, { "900g", "900 g", 3.8 } }),
				brands = { B.celia, B.lumare, B.quintal },
				perishMinutes = 40,
			},
			{
				family = "choco_milk",
				category = "drinks",
				display = "fridge",
				icon = "🥛",
				units = 12,
				base = 3,
				sizes = sizes({ { "200ml", "200 ml", 1, 24 }, { "1l", "1 L", 3.2 } }),
				brands = { B.celia, B.nortense },
			},
			-- Mercearia (prateleira)
			{
				family = "rice",
				category = "grocery",
				display = "shelf",
				icon = "🍚",
				units = 10,
				base = 7,
				sizes = sizes({ { "1kg", "1 kg", 1, 20 }, { "5kg", "5 kg", 4.6 } }),
				brands = { B.pratavio, B.nortense, B.celia },
			},
			{
				family = "beans",
				category = "grocery",
				display = "shelf",
				icon = "🥫",
				units = 20,
				base = 9,
				sizes = sizes({ { "1kg", "1 kg", 1 }, { "2kg", "2 kg", 1.9, 10 } }),
				brands = { B.pratavio, B.nortense, B.quintal },
			},
			{
				family = "spaghetti",
				category = "grocery",
				display = "shelf",
				icon = "🍝",
				units = 20,
				base = 5,
				sizes = sizes({ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 10 } }),
				brands = { B.bravana, B.celia, B.quintal },
			},
			{
				family = "oil",
				category = "grocery",
				display = "shelf",
				icon = "🥫",
				units = 12,
				base = 8,
				sizes = sizes({ { "900ml", "900 ml", 1 }, { "2l", "2 L", 2.1, 6 } }),
				brands = { B.pratavio, B.ocaviva },
			},
			{
				family = "sugar",
				category = "grocery",
				display = "shelf",
				icon = "🧂",
				units = 10,
				base = 5,
				sizes = sizes({ { "1kg", "1 kg", 1, 20 }, { "5kg", "5 kg", 4.5 } }),
				brands = { B.nortense, B.quintal },
			},
			{
				family = "coffee_ground",
				category = "grocery",
				display = "shelf",
				icon = "☕",
				units = 20,
				base = 14,
				sizes = sizes({ { "250g", "250 g", 1 }, { "500g", "500 g", 1.9, 10 } }),
				brands = { B.bravana, B.celia, B.nortense },
			},
			{
				family = "flour",
				category = "grocery",
				display = "shelf",
				icon = "🌾",
				units = 10,
				base = 5,
				sizes = sizes({ { "1kg", "1 kg", 1 } }),
				brands = { B.pratavio, B.celia },
			},
			{
				family = "salt",
				category = "grocery",
				display = "shelf",
				icon = "🧂",
				units = 20,
				base = 3,
				sizes = sizes({ { "1kg", "1 kg", 1 } }),
				brands = { B.brisamar, B.quintal },
			},
			{
				family = "cookies",
				category = "grocery",
				display = "shelf",
				icon = "🍪",
				units = 24,
				base = 4,
				sizes = sizes({ { "130g", "130 g", 1 }, { "400g", "400 g", 2.6, 12 } }),
				brands = { B.bravana, B.celia, B.quintal },
			},
			{
				family = "tomato_sauce",
				category = "grocery",
				display = "shelf",
				icon = "🍅",
				units = 24,
				base = 3,
				sizes = sizes({ { "340g", "340 g", 1 } }),
				brands = { B.celia, B.pratavio, B.quintal },
			},
			{
				family = "uht_milk",
				category = "grocery",
				display = "shelf",
				icon = "🥛",
				units = 12,
				base = 5,
				sizes = sizes({ { "1l", "1 L", 1 } }),
				brands = { B.celia, B.lumare, B.nortense, B.quintal },
			},
			{
				family = "cereal",
				category = "grocery",
				display = "shelf",
				icon = "🥣",
				units = 12,
				base = 12,
				sizes = sizes({ { "300g", "300 g", 1 }, { "700g", "700 g", 2.1, 6 } }),
				brands = { B.bravana, B.ocaviva },
			},
			-- Hortifrúti (prateleira, perecível)
			{
				family = "tomato",
				category = "produce",
				display = "shelf",
				icon = "🍅",
				units = 20,
				base = 4,
				sizes = sizes({ { "500g", "bandeja 500 g", 1 } }),
				brands = { B.quintal, B.ocaviva },
				perishMinutes = 12,
			},
			{
				family = "potato",
				category = "produce",
				display = "shelf",
				icon = "🥔",
				units = 10,
				base = 6,
				sizes = sizes({ { "1kg", "1 kg", 1 }, { "2kg", "2 kg", 1.9 } }),
				brands = { B.quintal, B.nortense },
				perishMinutes = 30,
			},
			{
				family = "onion",
				category = "produce",
				display = "shelf",
				icon = "🧅",
				units = 10,
				base = 5,
				sizes = sizes({ { "1kg", "1 kg", 1 } }),
				brands = { B.quintal, B.nortense },
				perishMinutes = 30,
			},
			{
				family = "orange",
				category = "produce",
				display = "shelf",
				icon = "🍊",
				units = 10,
				base = 6,
				sizes = sizes({ { "1kg", "1 kg", 1 }, { "3kg", "saco 3 kg", 2.7, 6 } }),
				brands = { B.ocaviva, B.quintal },
				perishMinutes = 15,
			},
			-- Congelados (freezer)
			{
				family = "ice_cream",
				category = "frozen",
				display = "freezer",
				icon = "🍨",
				units = 6,
				base = 18,
				sizes = sizes({ { "1l5", "1,5 L", 1 }, { "2l", "2 L", 1.3 } }),
				brands = { B.brisamar, B.bravana, B.celia },
			},
			{
				family = "pizza",
				category = "frozen",
				display = "freezer",
				icon = "🍕",
				units = 8,
				base = 16,
				sizes = sizes({ { "460g", "460 g", 1 } }),
				brands = { B.bravana, B.celia, B.quintal },
			},
			{
				family = "lasagna",
				category = "frozen",
				display = "freezer",
				icon = "🍝",
				units = 8,
				base = 15,
				sizes = sizes({ { "600g", "600 g", 1 } }),
				brands = { B.celia, B.pratavio },
			},
			{
				family = "burger",
				category = "frozen",
				display = "freezer",
				icon = "🍔",
				units = 12,
				base = 10,
				sizes = sizes({ { "4un", "4 un.", 1 }, { "12un", "12 un.", 2.8, 6 } }),
				brands = { B.bravana, B.nortense },
			},
			{
				family = "fries",
				category = "frozen",
				display = "freezer",
				icon = "🍟",
				units = 10,
				base = 11,
				sizes = sizes({ { "400g", "400 g", 1 }, { "1kg", "1 kg", 2.2, 6 } }),
				brands = { B.quintal, B.bravana },
			},
			{
				family = "pdq_frozen",
				category = "frozen",
				display = "freezer",
				icon = "🧀",
				units = 10,
				base = 13,
				sizes = sizes({ { "400g", "400 g", 1 }, { "1kg", "1 kg", 2.2, 6 } }),
				brands = { B.celia, B.ocaviva },
			},
		},
	},
	{
		-- Limpeza, higiene, padaria, pet e mercearia extra.
		id = "L02",
		families = {
			fam(
				"detergent",
				"household",
				"shelf",
				"🧴",
				24,
				3,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"laundry_soap",
				"household",
				"shelf",
				"🧺",
				6,
				18,
				{ { "1kg", "1 kg", 1 }, { "3kg", "3 kg", 2.6 } },
				{ B.limpax, B.aurel, B.brisol }
			),
			fam(
				"softener",
				"household",
				"shelf",
				"🧺",
				6,
				12,
				{ { "2l", "2 L", 1 }, { "5l", "5 L", 2.2, 4 } },
				{ B.limpax, B.aurel }
			),
			fam(
				"bleach",
				"household",
				"shelf",
				"🧴",
				12,
				5,
				{ { "1l", "1 L", 1 }, { "2l", "2 L", 1.8, 6 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"sponge",
				"household",
				"shelf",
				"🧽",
				24,
				4,
				{ { "3un", "3 un.", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"trash_bags",
				"household",
				"shelf",
				"🗑",
				12,
				9,
				{ { "30l", "30 L", 1 }, { "100l", "100 L", 1.6 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"toilet_paper",
				"household",
				"shelf",
				"🧻",
				8,
				14,
				{ { "4un", "4 rolos", 1 }, { "12un", "12 rolos", 2.7, 4 } },
				{ B.aurel, B.brisol, B.limpax }
			),
			fam(
				"paper_towel",
				"household",
				"shelf",
				"🧻",
				12,
				7,
				{ { "2un", "2 rolos", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"shampoo",
				"personal",
				"shelf",
				"🧴",
				12,
				16,
				{ { "350ml", "350 ml", 1 }, { "1l", "1 L", 2.4, 6 } },
				{ B.aurel, B.brisamar, B.brisol }
			),
			fam(
				"conditioner",
				"personal",
				"shelf",
				"🧴",
				12,
				17,
				{ { "350ml", "350 ml", 1 } },
				{ B.aurel, B.brisamar, B.brisol }
			),
			fam(
				"bar_soap",
				"personal",
				"shelf",
				"🧼",
				24,
				3,
				{ { "90g", "90 g", 1 }, { "6un", "6 un.", 5.2, 8 } },
				{ B.aurel, B.brisamar, B.brisol }
			),
			fam(
				"toothpaste",
				"personal",
				"shelf",
				"🦷",
				24,
				6,
				{ { "90g", "90 g", 1 } },
				{ B.aurel, B.brisol, B.lumare }
			),
			fam(
				"toothbrush",
				"personal",
				"shelf",
				"🦷",
				24,
				8,
				{ { "1un", "1 un.", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"deodorant",
				"personal",
				"shelf",
				"🧴",
				12,
				14,
				{ { "150ml", "150 ml", 1 } },
				{ B.aurel, B.brisamar }
			),
			fam(
				"diapers",
				"personal",
				"shelf",
				"🍼",
				6,
				45,
				{ { "p", "P (40 un.)", 1 }, { "m", "M (34 un.)", 1 }, { "g", "G (28 un.)", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"bread_loaf",
				"grocery",
				"shelf",
				"🍞",
				12,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.fornalha, B.celia, B.quintal },
				40
			),
			fam(
				"french_bread",
				"grocery",
				"shelf",
				"🥖",
				20,
				1,
				{ { "1un", "1 un.", 2 } },
				{ B.fornalha, B.celia },
				20
			),
			fam(
				"cake",
				"grocery",
				"shelf",
				"🍰",
				6,
				18,
				{ { "400g", "400 g", 1 } },
				{ B.fornalha, B.celia },
				40
			),
			fam(
				"toast",
				"grocery",
				"shelf",
				"🍞",
				20,
				6,
				{ { "160g", "160 g", 1 } },
				{ B.fornalha, B.quintal }
			),
			fam(
				"dog_food",
				"pet",
				"shelf",
				"🐶",
				4,
				40,
				{ { "3kg", "3 kg", 1 }, { "10kg", "10 kg", 2.9, 2 } },
				{ B.petuxa, B.nortense }
			),
			fam(
				"cat_food",
				"pet",
				"shelf",
				"🐱",
				6,
				30,
				{ { "1kg", "1 kg", 1 }, { "3kg", "3 kg", 2.6, 4 } },
				{ B.petuxa, B.nortense }
			),
			fam(
				"cat_litter",
				"pet",
				"shelf",
				"🐱",
				6,
				15,
				{ { "4kg", "4 kg", 1 } },
				{ B.petuxa, B.brisol }
			),
			fam(
				"pet_snack",
				"pet",
				"shelf",
				"🦴",
				20,
				7,
				{ { "65g", "65 g", 1 } },
				{ B.petuxa, B.nortense }
			),
			fam(
				"corn_flakes",
				"grocery",
				"shelf",
				"🌽",
				12,
				10,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"popcorn",
				"grocery",
				"shelf",
				"🍿",
				24,
				4,
				{ { "500g", "500 g", 1 }, { "micro", "micro-ondas", 1.2 } },
				{ B.bravana, B.quintal }
			),
			fam(
				"chocolate",
				"grocery",
				"shelf",
				"🍫",
				24,
				6,
				{ { "90g", "90 g", 1 }, { "200g", "200 g", 2 } },
				{ B.bravana, B.celia, B.ocaviva }
			),
			fam(
				"candy",
				"grocery",
				"shelf",
				"🍬",
				24,
				3,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.quintal }
			),
			fam(
				"chips",
				"grocery",
				"shelf",
				"🥔",
				24,
				7,
				{ { "90g", "90 g", 1 }, { "200g", "200 g", 1.9 } },
				{ B.bravana, B.quintal, B.nortense }
			),
			fam(
				"ketchup",
				"grocery",
				"shelf",
				"🍅",
				24,
				7,
				{ { "390g", "390 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"mayo",
				"grocery",
				"shelf",
				"🥚",
				24,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"eggs",
				"produce",
				"shelf",
				"🥚",
				10,
				12,
				{ { "12un", "12 un.", 1 }, { "30un", "30 un.", 2.3, 5 } },
				{ B.quintal, B.nortense },
				60
			),
			fam(
				"cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "150g", "150 g", 1 }, { "500g", "500 g", 3 } },
				{ B.celia, B.lumare },
				60
			),
			fam(
				"ham",
				"dairy",
				"fridge",
				"🥓",
				12,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.nortense },
				40
			),
			fam(
				"butter",
				"dairy",
				"fridge",
				"🧈",
				12,
				10,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.lumare }
			),
		},
	},
	{
		-- Papelaria, brinquedos, farmácia e mercearia/bebidas extra.
		id = "L03",
		families = {
			fam(
				"notebook",
				"stationery",
				"shelf",
				"📓",
				12,
				12,
				{ { "96f", "96 fls", 1 }, { "200f", "200 fls", 1.7 } },
				{ B.escriba, B.traco, B.aurel }
			),
			fam(
				"pen",
				"stationery",
				"shelf",
				"📝",
				36,
				2,
				{ { "blue", "azul", 1 }, { "black", "preta", 1 }, { "red", "vermelha", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"pencil",
				"stationery",
				"shelf",
				"📝",
				36,
				2,
				{ { "hb", "HB", 1 }, { "2b", "2B", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"glue",
				"stationery",
				"shelf",
				"📎",
				24,
				4,
				{ { "40g", "40 g", 1 }, { "90g", "90 g", 1.8 } },
				{ B.escriba, B.traco }
			),
			fam(
				"sketchbook",
				"stationery",
				"shelf",
				"📒",
				12,
				15,
				{ { "a4", "A4", 1 }, { "a3", "A3", 1.8 } },
				{ B.escriba, B.aurel }
			),
			fam(
				"paint_set",
				"stationery",
				"shelf",
				"🎨",
				12,
				25,
				{ { "12c", "12 cores", 1 }, { "24c", "24 cores", 1.7 } },
				{ B.traco, B.aurel }
			),
			fam(
				"book_novel",
				"stationery",
				"shelf",
				"📚",
				12,
				35,
				{ { "pocket", "bolso", 1 }, { "std", "padrão", 1.5 } },
				{ B.escriba, B.aurel, B.traco }
			),
			fam(
				"ball",
				"toys",
				"shelf",
				"⚽",
				12,
				30,
				{ { "n3", "nº 3", 0.8 }, { "n5", "nº 5", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"puzzle",
				"toys",
				"shelf",
				"🧩",
				12,
				28,
				{ { "500p", "500 peças", 1 }, { "1000p", "1000 peças", 1.6 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"board_game",
				"toys",
				"shelf",
				"🎲",
				6,
				60,
				{ { "std", "padrão", 1 }, { "deluxe", "luxo", 1.6 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"plush",
				"toys",
				"shelf",
				"🧸",
				12,
				35,
				{ { "s", "P", 1 }, { "m", "M", 1.6 }, { "l", "G", 2.4, 6 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_car",
				"toys",
				"shelf",
				"🚗",
				24,
				12,
				{ { "1_64", "1:64", 1 }, { "1_24", "1:24", 3, 6 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"basketball",
				"toys",
				"shelf",
				"🏀",
				12,
				45,
				{ { "std", "oficial", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"vitamin_c",
				"pharmacy",
				"shelf",
				"💊",
				24,
				18,
				{ { "30c", "30 cáps", 1 }, { "60c", "60 cáps", 1.7 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"bandage",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				8,
				{ { "20u", "20 un", 1 }, { "40u", "40 un", 1.7 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"sunscreen",
				"pharmacy",
				"shelf",
				"🧴",
				12,
				35,
				{ { "fps30", "FPS 30", 1 }, { "fps50", "FPS 50", 1.25 } },
				{ B.vitalis, B.farmavida, B.aurel }
			),
			fam(
				"alcohol_gel",
				"pharmacy",
				"shelf",
				"🧴",
				24,
				7,
				{ { "70ml", "70 ml", 1 }, { "500ml", "500 ml", 3, 12 } },
				{ B.vitalis, B.farmavida, B.limpax }
			),
			fam(
				"cotton",
				"pharmacy",
				"shelf",
				"⚪",
				24,
				6,
				{ { "50g", "50 g", 1 }, { "100g", "100 g", 1.7 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"mouthwash",
				"pharmacy",
				"shelf",
				"🧴",
				12,
				16,
				{ { "250ml", "250 ml", 1 }, { "500ml", "500 ml", 1.7 } },
				{ B.vitalis, B.farmavida, B.aurel }
			),
			fam(
				"granola_bar",
				"grocery",
				"shelf",
				"🍫",
				24,
				3,
				{ { "1u", "unidade", 1 }, { "6u", "caixa 6", 5, 8 } },
				{ B.lumare, B.ocaviva, B.quintal }
			),
			fam(
				"olive_oil",
				"grocery",
				"shelf",
				"🥫",
				12,
				28,
				{ { "500ml", "500 ml", 1 }, { "1l", "1 L", 1.8 } },
				{ B.bravana, B.ocaviva, B.nortense }
			),
			fam(
				"vinegar",
				"grocery",
				"shelf",
				"🥫",
				12,
				4,
				{ { "750ml", "750 ml", 1 } },
				{ B.lumare, B.quintal, B.pratavio }
			),
			fam(
				"mustard",
				"grocery",
				"shelf",
				"🥫",
				12,
				7,
				{ { "200g", "200 g", 1 }, { "400g", "400 g", 1.7 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"honey",
				"grocery",
				"shelf",
				"🍯",
				12,
				22,
				{ { "300g", "300 g", 1 }, { "1kg", "1 kg", 2.6 } },
				{ B.celia, B.ocaviva }
			),
			fam(
				"coconut_water",
				"drinks",
				"fridge",
				"🥥",
				24,
				5,
				{ { "330ml", "330 ml", 1 }, { "1l", "1 L", 2.4, 12 } },
				{ B.brisamar, B.ocaviva, B.nortense }
			),
			fam(
				"tea_bags",
				"grocery",
				"shelf",
				"☕",
				24,
				6,
				{ { "10s", "10 sachês", 1 }, { "25s", "25 sachês", 2.2 } },
				{ B.lumare, B.celia }
			),
			fam(
				"oatmeal",
				"grocery",
				"shelf",
				"🥣",
				12,
				8,
				{ { "250g", "250 g", 1 }, { "500g", "500 g", 1.8 } },
				{ B.lumare, B.ocaviva, B.quintal }
			),
		},
	},
	{
		-- Mercearia, bebidas, frios, congelados, casa, higiene, pet, papelaria, brinquedos e farmácia.
		id = "L04",
		families = {
			fam(
				"lentils",
				"grocery",
				"shelf",
				"🥫",
				24,
				6,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.pratavio, B.nortense }
			),
			fam(
				"chickpeas",
				"grocery",
				"shelf",
				"🥫",
				24,
				7,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.pratavio, B.nortense }
			),
			fam(
				"cornmeal",
				"grocery",
				"shelf",
				"🌽",
				24,
				4,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.quintal, B.nortense }
			),
			fam(
				"tapioca",
				"grocery",
				"shelf",
				"🥣",
				24,
				6,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"coffee_beans",
				"grocery",
				"shelf",
				"☕",
				12,
				22,
				{ { "250g", "250 g", 1 }, { "500g", "500 g", 1.9 }, { "1kg", "1 kg", 3.6, 6 } },
				{ B.fornalha, B.aurel, B.nortense }
			),
			fam(
				"instant_coffee",
				"grocery",
				"shelf",
				"☕",
				12,
				14,
				{ { "50g", "50 g", 1 }, { "100g", "100 g", 1.8 }, { "200g", "200 g", 3.3, 6 } },
				{ B.fornalha, B.aurel, B.nortense }
			),
			fam(
				"powdered_milk",
				"grocery",
				"shelf",
				"🥛",
				12,
				16,
				{ { "400g", "400 g", 1 }, { "800g", "800 g", 1.9, 6 } },
				{ B.celia, B.nortense, B.quintal }
			),
			fam("jam", "grocery", "shelf", "🍓", 12, 10, {
				{ "strawberry", "morango", 1 },
				{ "grape", "uva", 1 },
				{ "guava", "goiabada", 0.9 },
			}, { B.celia, B.ocaviva, B.quintal }),
			fam(
				"peanut_butter",
				"grocery",
				"shelf",
				"🥜",
				12,
				14,
				{ { "250g", "250 g", 1 }, { "500g", "500 g", 1.8, 6 } },
				{ B.ocaviva, B.vitalis, B.nortense }
			),
			fam("crackers", "grocery", "shelf", "🍘", 24, 5, {
				{ "salt", "água e sal", 1 },
				{ "cream", "cream cracker", 1 },
				{ "whole", "integral", 1.2 },
			}, { B.celia, B.quintal, B.nortense }),
			fam("wafer", "grocery", "shelf", "🍫", 36, 3, {
				{ "choco", "chocolate", 1 },
				{ "vanilla", "baunilha", 1 },
				{ "strawberry", "morango", 1 },
			}, { B.petuxa, B.quintal, B.bravana }),
			fam(
				"noodles",
				"grocery",
				"shelf",
				"🍜",
				36,
				3,
				{ { "chicken", "galinha", 1 }, { "beef", "carne", 1 }, { "veg", "legumes", 1 } },
				{ B.nortense, B.quintal, B.bravana }
			),
			fam(
				"canned_corn",
				"grocery",
				"shelf",
				"🌽",
				24,
				5,
				{ { "170g", "170 g", 1 }, { "300g", "300 g", 1.6 } },
				{ B.celia, B.quintal, B.pratavio }
			),
			fam(
				"canned_peas",
				"grocery",
				"shelf",
				"🥫",
				24,
				5,
				{ { "170g", "170 g", 1 }, { "300g", "300 g", 1.6 } },
				{ B.celia, B.quintal, B.pratavio }
			),
			fam(
				"tuna",
				"grocery",
				"shelf",
				"🐟",
				24,
				9,
				{ { "oil", "em óleo", 1 }, { "water", "ao natural", 1 }, { "pate", "patê", 0.9 } },
				{ B.brisamar, B.nortense, B.pratavio }
			),
			fam(
				"sardines",
				"grocery",
				"shelf",
				"🐟",
				24,
				6,
				{ { "oil", "em óleo", 1 }, { "tomato", "ao tomate", 1 } },
				{ B.brisamar, B.nortense, B.pratavio }
			),
			fam(
				"coconut_milk",
				"grocery",
				"shelf",
				"🥥",
				24,
				6,
				{ { "200ml", "200 ml", 1 }, { "500ml", "500 ml", 2.1 } },
				{ B.ocaviva, B.brisamar, B.quintal }
			),
			fam(
				"condensed_milk",
				"grocery",
				"shelf",
				"🥫",
				24,
				7,
				{ { "395g", "395 g", 1 }, { "box", "caixinha", 0.9 } },
				{ B.celia, B.nortense, B.quintal }
			),
			fam(
				"cream_box",
				"grocery",
				"shelf",
				"🥛",
				24,
				5,
				{ { "200g", "200 g", 1 }, { "light", "light", 1.1 } },
				{ B.celia, B.nortense, B.quintal }
			),
			fam(
				"gelatin",
				"grocery",
				"shelf",
				"🍮",
				48,
				2,
				{ { "strawberry", "morango", 1 }, { "lemon", "limão", 1 }, { "grape", "uva", 1 } },
				{ B.petuxa, B.quintal, B.celia }
			),
			fam("cake_mix", "grocery", "shelf", "🎂", 24, 7, {
				{ "choco", "chocolate", 1 },
				{ "vanilla", "baunilha", 1 },
				{ "carrot", "cenoura", 1.1 },
			}, { B.celia, B.petuxa, B.quintal }),
			fam(
				"pepper",
				"grocery",
				"shelf",
				"🧂",
				36,
				4,
				{ { "ground", "em pó", 1 }, { "grain", "em grão", 1.3 } },
				{ B.celia, B.pratavio, B.nortense }
			),
			fam(
				"oregano",
				"grocery",
				"shelf",
				"🌿",
				36,
				3,
				{ { "10g", "10 g", 1 }, { "50g", "50 g", 3.5 } },
				{ B.celia, B.pratavio, B.ocaviva }
			),
			fam(
				"soy_sauce",
				"grocery",
				"shelf",
				"🥢",
				24,
				6,
				{ { "150ml", "150 ml", 1 }, { "500ml", "500 ml", 2.4 } },
				{ B.nortense, B.bravana, B.quintal }
			),
			fam(
				"hot_sauce",
				"grocery",
				"shelf",
				"🧂",
				24,
				5,
				{ { "60ml", "60 ml", 1 }, { "150ml", "150 ml", 1.9 } },
				{ B.fornalha, B.nortense, B.bravana }
			),
			fam(
				"olives",
				"grocery",
				"shelf",
				"🥫",
				24,
				9,
				{ { "green", "verdes", 1 }, { "black", "pretas", 1.2 } },
				{ B.pratavio, B.aurel, B.celia }
			),
			fam(
				"palm_heart",
				"grocery",
				"shelf",
				"🥫",
				12,
				16,
				{ { "300g", "300 g", 1 }, { "500g", "500 g", 1.6 } },
				{ B.ocaviva, B.aurel, B.celia }
			),
			fam(
				"lemonade",
				"drinks",
				"fridge",
				"🍋",
				12,
				6,
				{ { "350ml", "350 ml", 1 }, { "1l", "1 L", 2.2, 6 } },
				{ B.lumare, B.brisamar, B.quintal }
			),
			fam("sports_drink", "drinks", "fridge", "🧃", 12, 6, {
				{ "lemon", "limão", 1 },
				{ "orange", "laranja", 1 },
				{ "berry", "frutas vermelhas", 1 },
			}, { B.bravana, B.vitalis, B.nortense }),
			fam(
				"apple_juice",
				"drinks",
				"fridge",
				"🍎",
				12,
				6,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 2.6, 6 } },
				{ B.lumare, B.ocaviva, B.quintal }
			),
			fam(
				"mango_juice",
				"drinks",
				"fridge",
				"🥭",
				12,
				6,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 2.6, 6 } },
				{ B.lumare, B.ocaviva, B.quintal }
			),
			fam(
				"cold_brew",
				"drinks",
				"fridge",
				"☕",
				12,
				9,
				{ { "250ml", "250 ml", 1 }, { "vanilla", "baunilha", 1.1 } },
				{ B.fornalha, B.aurel }
			),
			fam(
				"cream_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				8,
				{ { "150g", "150 g", 1 }, { "light", "light", 1.1 }, { "250g", "250 g", 1.5 } },
				{ B.celia, B.nortense, B.quintal },
				120
			),
			fam(
				"mozzarella",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "sliced", "fatiada", 1 }, { "block", "peça", 2.2, 6 } },
				{ B.celia, B.nortense, B.pratavio },
				120
			),
			fam(
				"parmesan",
				"dairy",
				"fridge",
				"🧀",
				12,
				15,
				{ { "grated", "ralado", 1 }, { "piece", "pedaço", 1.8 } },
				{ B.aurel, B.pratavio }
			),
			fam(
				"kefir",
				"dairy",
				"fridge",
				"🥛",
				12,
				9,
				{ { "natural", "natural", 1 }, { "strawberry", "morango", 1.1 } },
				{ B.ocaviva, B.vitalis },
				90
			),
			fam("frozen_veg", "frozen", "freezer", "🥦", 12, 10, {
				{ "mix", "seleta", 1 },
				{ "broccoli", "brócolis", 1.2 },
				{ "peas", "ervilha", 0.9 },
			}, { B.quintal, B.celia, B.nortense }),
			fam(
				"fish_fillet",
				"frozen",
				"freezer",
				"🐟",
				12,
				22,
				{ { "400g", "400 g", 1 }, { "1kg", "1 kg", 2.3, 6 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"nuggets",
				"frozen",
				"freezer",
				"🍗",
				12,
				14,
				{ { "300g", "300 g", 1 }, { "1kg", "1 kg", 3, 6 } },
				{ B.fornalha, B.nortense, B.quintal }
			),
			fam("popsicle", "frozen", "freezer", "🍡", 24, 4, {
				{ "lemon", "limão", 1 },
				{ "strawberry", "morango", 1 },
				{ "coconut", "coco", 1.1 },
			}, { B.petuxa, B.brisamar, B.quintal }),
			fam(
				"cheese_bread",
				"frozen",
				"freezer",
				"🧀",
				12,
				14,
				{ { "400g", "400 g", 1 }, { "1kg", "1 kg", 2.3, 6 } },
				{ B.celia, B.fornalha, B.quintal }
			),
			fam(
				"waffles",
				"frozen",
				"freezer",
				"🥞",
				12,
				12,
				{ { "classic", "tradicional", 1 }, { "choco", "chocolate", 1.1 } },
				{ B.petuxa, B.aurel }
			),
			fam(
				"foil",
				"household",
				"shelf",
				"🧻",
				24,
				7,
				{ { "7m", "7,5 m", 1 }, { "30m", "30 m", 3 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"cling_film",
				"household",
				"shelf",
				"🧻",
				24,
				6,
				{ { "15m", "15 m", 1 }, { "30m", "30 m", 1.8 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"candles",
				"household",
				"shelf",
				"🔥",
				24,
				6,
				{ { "4un", "4 un", 1 }, { "8un", "8 un", 1.8 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"light_bulb",
				"household",
				"shelf",
				"💡",
				24,
				12,
				{ { "9w", "9 W", 1 }, { "15w", "15 W", 1.4 } },
				{ B.limpax, B.aurel, B.brisol }
			),
			fam(
				"batteries",
				"household",
				"shelf",
				"🔋",
				24,
				10,
				{ { "aa", "AA", 1 }, { "aaa", "AAA", 1 }, { "9v", "9 V", 1.8 } },
				{ B.limpax, B.aurel, B.brisol }
			),
			fam(
				"glass_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				9,
				{ { "500ml", "500 ml", 1 }, { "refil", "refil", 0.8 } },
				{ B.limpax, B.brisol }
			),
			fam("disinfectant", "household", "shelf", "🧴", 12, 8, {
				{ "lavender", "lavanda", 1 },
				{ "pine", "pinho", 1 },
				{ "citrus", "cítrico", 1 },
			}, { B.limpax, B.brisol, B.aurel }),
			fam(
				"rubber_gloves",
				"household",
				"shelf",
				"🧤",
				24,
				7,
				{ { "s", "P", 1 }, { "m", "M", 1 }, { "l", "G", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"hand_cream",
				"personal",
				"shelf",
				"🧴",
				24,
				12,
				{ { "50g", "50 g", 1 }, { "100g", "100 g", 1.7 } },
				{ B.aurel, B.vitalis, B.brisol }
			),
			fam(
				"lip_balm",
				"personal",
				"shelf",
				"💄",
				36,
				8,
				{ { "plain", "incolor", 1 }, { "cherry", "cereja", 1 }, { "spf", "FPS 15", 1.3 } },
				{ B.aurel, B.vitalis, B.brisol }
			),
			fam(
				"razor",
				"personal",
				"shelf",
				"🧴",
				24,
				9,
				{ { "2un", "2 un", 1 }, { "4un", "4 un", 1.8 } },
				{ B.aurel, B.brisol, B.limpax }
			),
			fam(
				"cotton_swabs",
				"personal",
				"shelf",
				"🧴",
				36,
				4,
				{ { "75un", "75 un", 1 }, { "150un", "150 un", 1.8 } },
				{ B.brisol, B.vitalis, B.limpax }
			),
			fam(
				"wet_wipes",
				"personal",
				"shelf",
				"🧻",
				24,
				8,
				{ { "50un", "50 un", 1 }, { "100un", "100 un", 1.8 } },
				{ B.brisol, B.vitalis, B.limpax }
			),
			fam(
				"body_lotion",
				"personal",
				"shelf",
				"🧴",
				12,
				14,
				{ { "200ml", "200 ml", 1 }, { "400ml", "400 ml", 1.8 } },
				{ B.aurel, B.vitalis, B.brisol }
			),
			fam(
				"bird_seed",
				"pet",
				"shelf",
				"🐦",
				12,
				9,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"fish_food",
				"pet",
				"shelf",
				"🐠",
				24,
				7,
				{ { "flakes", "flocos", 1 }, { "pellets", "grânulos", 1 } },
				{ B.petuxa, B.brisamar }
			),
			fam(
				"pet_shampoo",
				"pet",
				"shelf",
				"🛁",
				12,
				14,
				{ { "dog", "cães", 1 }, { "cat", "gatos", 1 } },
				{ B.petuxa, B.aurel }
			),
			fam(
				"eraser",
				"stationery",
				"shelf",
				"📝",
				48,
				2,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.6 } },
				{ B.escriba, B.traco }
			),
			fam(
				"markers",
				"stationery",
				"shelf",
				"🎨",
				24,
				9,
				{ { "6", "6 cores", 1 }, { "12", "12 cores", 1.8 } },
				{ B.escriba, B.traco, B.aurel }
			),
			fam(
				"folder",
				"stationery",
				"shelf",
				"📁",
				24,
				5,
				{ { "blue", "azul", 1 }, { "black", "preta", 1 }, { "clear", "transparente", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"scissors",
				"stationery",
				"shelf",
				"📎",
				24,
				7,
				{ { "school", "escolar", 1 }, { "office", "escritório", 1.6 } },
				{ B.escriba, B.traco }
			),
			fam(
				"tape",
				"stationery",
				"shelf",
				"📎",
				36,
				4,
				{ { "clear", "transparente", 1 }, { "masking", "crepe", 1.2 } },
				{ B.escriba, B.traco }
			),
			fam(
				"kite",
				"toys",
				"shelf",
				"🎈",
				12,
				12,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.7 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"yo_yo",
				"toys",
				"shelf",
				"🎈",
				24,
				6,
				{ { "classic", "clássico", 1 }, { "light", "com luz", 1.6 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"blocks",
				"toys",
				"shelf",
				"🧱",
				12,
				28,
				{ { "50pc", "50 peças", 1 }, { "120pc", "120 peças", 2 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"bubbles",
				"toys",
				"shelf",
				"🧼",
				24,
				5,
				{ { "60ml", "60 ml", 1 }, { "wand", "varinha", 1.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"thermometer",
				"pharmacy",
				"shelf",
				"🩺",
				12,
				24,
				{ { "digital", "digital", 1 }, { "flex", "ponta flexível", 1.2 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"gauze",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				6,
				{ { "10un", "10 un", 1 }, { "roll", "rolo", 1.2 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"saline",
				"pharmacy",
				"shelf",
				"💧",
				24,
				5,
				{ { "250ml", "250 ml", 1 }, { "500ml", "500 ml", 1.7 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"lozenges",
				"pharmacy",
				"shelf",
				"🍬",
				36,
				7,
				{ { "mint", "menta", 1 }, { "honey", "mel e limão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"multivitamin",
				"pharmacy",
				"shelf",
				"💊",
				24,
				22,
				{ { "30", "30 cáps", 1 }, { "60", "60 cáps", 1.8 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Mercearia, doces, bebidas, frios, congelados, casa, higiene, pet, papelaria, brinquedos e farmácia (2ª leva).
		id = "L05",
		families = {
			fam(
				"quinoa",
				"grocery",
				"shelf",
				"🥣",
				24,
				12,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.ocaviva, B.vitalis, B.celia }
			),
			fam(
				"couscous",
				"grocery",
				"shelf",
				"🥣",
				24,
				7,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"brown_rice",
				"grocery",
				"shelf",
				"🍚",
				24,
				8,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.nortense, B.ocaviva }
			),
			fam(
				"black_beans",
				"grocery",
				"shelf",
				"🥫",
				24,
				8,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.nortense, B.quintal }
			),
			fam(
				"farofa",
				"grocery",
				"shelf",
				"🥣",
				24,
				5,
				{ { "plain", "tradicional", 1 }, { "bacon", "bacon", 1.2 } },
				{ B.celia, B.fornalha, B.quintal }
			),
			fam(
				"manioc_flour",
				"grocery",
				"shelf",
				"🥣",
				24,
				6,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8, 12 } },
				{ B.celia, B.nortense }
			),
			fam(
				"corn_starch",
				"grocery",
				"shelf",
				"🌽",
				24,
				5,
				{ { "200g", "200 g", 1 }, { "500g", "500 g", 2.1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"baking_powder",
				"grocery",
				"shelf",
				"🧁",
				36,
				3,
				{ { "100g", "100 g", 1 }, { "250g", "250 g", 2.1 } },
				{ B.celia, B.petuxa }
			),
			fam(
				"cocoa",
				"grocery",
				"shelf",
				"🍫",
				24,
				10,
				{ { "200g", "200 g", 1 }, { "400g", "400 g", 1.8 } },
				{ B.aurel, B.petuxa, B.nortense }
			),
			fam(
				"sprinkles",
				"grocery",
				"shelf",
				"🍬",
				36,
				4,
				{ { "choco", "chocolate", 1 }, { "color", "coloridos", 1 } },
				{ B.petuxa, B.celia }
			),
			fam(
				"dulce",
				"grocery",
				"shelf",
				"🍮",
				24,
				9,
				{ { "pot", "pote", 1 }, { "bar", "tablete", 0.8 } },
				{ B.celia, B.ocaviva, B.quintal }
			),
			fam(
				"pacoca",
				"grocery",
				"shelf",
				"🥜",
				48,
				2,
				{ { "unit", "unidade", 1 }, { "tube", "tubo", 4.5, 12 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"marshmallow",
				"grocery",
				"shelf",
				"🍬",
				24,
				6,
				{ { "250g", "250 g", 1 }, { "mini", "mini", 1 } },
				{ B.petuxa, B.bravana }
			),
			fam(
				"gum",
				"grocery",
				"shelf",
				"🍬",
				48,
				2,
				{ { "mint", "menta", 1 }, { "fruit", "frutas", 1 }, { "strawberry", "morango", 1 } },
				{ B.petuxa, B.bravana, B.quintal }
			),
			fam(
				"lollipop",
				"grocery",
				"shelf",
				"🍭",
				48,
				2,
				{ { "fruit", "frutas", 1 }, { "cola", "cola", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"nuts_mix",
				"grocery",
				"shelf",
				"🥜",
				24,
				14,
				{ { "100g", "100 g", 1 }, { "250g", "250 g", 2.2 } },
				{ B.ocaviva, B.vitalis, B.aurel }
			),
			fam(
				"raisins",
				"grocery",
				"shelf",
				"🍇",
				24,
				8,
				{ { "100g", "100 g", 1 }, { "250g", "250 g", 2.2 } },
				{ B.ocaviva, B.quintal }
			),
			fam(
				"peanuts",
				"grocery",
				"shelf",
				"🥜",
				36,
				5,
				{ { "salted", "salgado", 1 }, { "japanese", "japonês", 1.2 } },
				{ B.petuxa, B.quintal, B.nortense }
			),
			fam(
				"pretzels",
				"grocery",
				"shelf",
				"🥨",
				24,
				7,
				{ { "classic", "tradicional", 1 }, { "garlic", "alho", 1.1 } },
				{ B.bravana, B.quintal }
			),
			fam(
				"rice_cakes",
				"grocery",
				"shelf",
				"🍘",
				24,
				6,
				{ { "plain", "natural", 1 }, { "choco", "chocolate", 1.3 } },
				{ B.vitalis, B.ocaviva }
			),
			fam(
				"tortillas",
				"grocery",
				"shelf",
				"🌮",
				12,
				9,
				{ { "8un", "8 un", 1 }, { "whole", "integral", 1.15 } },
				{ B.fornalha, B.nortense }
			),
			fam(
				"bbq_sauce",
				"grocery",
				"shelf",
				"🍖",
				24,
				8,
				{ { "300ml", "300 ml", 1 }, { "smoked", "defumado", 1.1 } },
				{ B.fornalha, B.bravana }
			),
			fam(
				"pesto",
				"grocery",
				"shelf",
				"🌿",
				12,
				14,
				{ { "190g", "190 g", 1 }, { "red", "rosso", 1.1 } },
				{ B.aurel, B.pratavio }
			),
			fam(
				"coconut_flakes",
				"grocery",
				"shelf",
				"🥥",
				24,
				5,
				{ { "50g", "50 g", 1 }, { "100g", "100 g", 1.8 } },
				{ B.ocaviva, B.celia }
			),
			fam(
				"chia",
				"grocery",
				"shelf",
				"🥣",
				24,
				10,
				{ { "150g", "150 g", 1 }, { "300g", "300 g", 1.8 } },
				{ B.ocaviva, B.vitalis }
			),
			fam(
				"almond_milk",
				"drinks",
				"fridge",
				"🥛",
				12,
				12,
				{ { "1l", "1 L", 1 }, { "vanilla", "baunilha", 1.1 } },
				{ B.ocaviva, B.vitalis }
			),
			fam(
				"oat_milk",
				"drinks",
				"fridge",
				"🥛",
				12,
				11,
				{ { "1l", "1 L", 1 }, { "barista", "barista", 1.15 } },
				{ B.ocaviva, B.vitalis, B.nortense }
			),
			fam(
				"guava_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				6,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 2.6, 6 } },
				{ B.lumare, B.ocaviva, B.quintal }
			),
			fam(
				"passion_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				7,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 2.6, 6 } },
				{ B.lumare, B.ocaviva, B.quintal }
			),
			fam(
				"tonic",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "350 ml", 1 }, { "zero", "zero", 1 } },
				{ B.bravana, B.brisamar }
			),
			fam(
				"ginger_ale",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "350 ml", 1 }, { "zero", "zero", 1 } },
				{ B.bravana, B.brisamar }
			),
			fam("milkshake", "drinks", "fridge", "🥤", 12, 8, {
				{ "choco", "chocolate", 1 },
				{ "strawberry", "morango", 1 },
				{ "vanilla", "baunilha", 1 },
			}, { B.celia, B.petuxa }),
			fam("drink_yogurt", "dairy", "fridge", "🥛", 12, 6, {
				{ "strawberry", "morango", 1 },
				{ "peach", "pêssego", 1 },
				{ "plain", "natural", 1 },
			}, { B.celia, B.nortense, B.quintal }),
			fam(
				"petit",
				"dairy",
				"fridge",
				"🍓",
				24,
				4,
				{ { "strawberry", "morango", 1 }, { "choco", "chocolate", 1.1 } },
				{ B.celia, B.petuxa }
			),
			fam(
				"ricotta",
				"dairy",
				"fridge",
				"🧀",
				12,
				9,
				{ { "250g", "250 g", 1 }, { "light", "light", 1.1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"cottage",
				"dairy",
				"fridge",
				"🧀",
				12,
				10,
				{ { "200g", "200 g", 1 }, { "light", "light", 1.1 } },
				{ B.celia, B.vitalis }
			),
			fam("pudding", "dairy", "fridge", "🍮", 24, 5, {
				{ "choco", "chocolate", 1 },
				{ "vanilla", "baunilha", 1 },
				{ "caramel", "caramelo", 1.1 },
			}, { B.celia, B.petuxa, B.quintal }),
			fam(
				"salami",
				"dairy",
				"fridge",
				"🥓",
				12,
				18,
				{ { "sliced", "fatiado", 1 }, { "piece", "peça", 2.2, 6 } },
				{ B.pratavio, B.fornalha }
			),
			fam(
				"turkey_breast",
				"dairy",
				"fridge",
				"🥓",
				12,
				16,
				{ { "200g", "200 g", 1 }, { "smoked", "defumado", 1.1 } },
				{ B.fornalha, B.nortense, B.celia }
			),
			fam(
				"sausage",
				"dairy",
				"fridge",
				"🌭",
				12,
				12,
				{ { "500g", "500 g", 1 }, { "chicken", "de frango", 0.9 } },
				{ B.fornalha, B.nortense, B.quintal }
			),
			fam(
				"bacon",
				"dairy",
				"fridge",
				"🥓",
				12,
				14,
				{ { "250g", "250 g", 1 }, { "cubes", "em cubos", 1.1 } },
				{ B.fornalha, B.nortense }
			),
			fam(
				"frozen_fries",
				"frozen",
				"freezer",
				"🍟",
				12,
				14,
				{ { "400g", "400 g", 1 }, { "1kg", "1 kg", 2.2, 6 } },
				{ B.fornalha, B.quintal, B.nortense }
			),
			fam(
				"acai_pulp",
				"frozen",
				"freezer",
				"🍇",
				24,
				8,
				{ { "100g", "100 g", 1 }, { "1kg", "1 kg", 7, 6 } },
				{ B.ocaviva, B.brisamar }
			),
			fam("fruit_pulp", "frozen", "freezer", "🍓", 24, 4, {
				{ "mango", "manga", 1 },
				{ "strawberry", "morango", 1 },
				{ "passion", "maracujá", 1.1 },
			}, { B.ocaviva, B.quintal }),
			fam(
				"shrimp",
				"frozen",
				"freezer",
				"🦐",
				12,
				38,
				{ { "400g", "400 g", 1 }, { "large", "graúdo", 1.4 } },
				{ B.brisamar, B.aurel }
			),
			fam(
				"burger_patty",
				"frozen",
				"freezer",
				"🍔",
				12,
				16,
				{ { "beef", "carne", 1 }, { "chicken", "frango", 0.85 }, { "veg", "vegetal", 1.1 } },
				{ B.fornalha, B.nortense, B.vitalis }
			),
			fam(
				"ice_cubes",
				"frozen",
				"freezer",
				"🧊",
				12,
				6,
				{ { "2kg", "2 kg", 1 }, { "5kg", "5 kg", 2.2, 6 } },
				{ B.brisamar, B.quintal }
			),
			fam("air_freshener", "household", "shelf", "🌸", 24, 9, {
				{ "lavender", "lavanda", 1 },
				{ "citrus", "cítrico", 1 },
				{ "baby", "talco", 1 },
			}, { B.limpax, B.brisol, B.aurel }),
			fam(
				"insect_spray",
				"household",
				"shelf",
				"🦟",
				24,
				14,
				{ { "300ml", "300 ml", 1 }, { "plug", "elétrico", 1.4 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"steel_wool",
				"household",
				"shelf",
				"🧽",
				36,
				3,
				{ { "8un", "8 un", 1 }, { "inox", "inox", 1.5 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"floor_cloth",
				"household",
				"shelf",
				"🧽",
				24,
				6,
				{ { "white", "branco", 1 }, { "micro", "microfibra", 1.6 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"napkins",
				"household",
				"shelf",
				"🧻",
				24,
				4,
				{ { "50un", "50 un", 1 }, { "100un", "100 un", 1.8 } },
				{ B.limpax, B.brisol, B.quintal }
			),
			fam(
				"plastic_cups",
				"household",
				"shelf",
				"🥤",
				24,
				5,
				{ { "200ml", "200 ml", 1 }, { "300ml", "300 ml", 1.3 } },
				{ B.limpax, B.quintal }
			),
			fam(
				"matches",
				"household",
				"shelf",
				"🔥",
				48,
				2,
				{ { "10cx", "10 caixas", 1 }, { "long", "longos", 1.6 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"charcoal",
				"household",
				"shelf",
				"🔥",
				12,
				14,
				{ { "3kg", "3 kg", 1 }, { "5kg", "5 kg", 1.6, 6 } },
				{ B.fornalha, B.quintal }
			),
			fam(
				"shower_gel",
				"personal",
				"shelf",
				"🧴",
				24,
				10,
				{ { "250ml", "250 ml", 1 }, { "500ml", "500 ml", 1.8 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_dye",
				"personal",
				"shelf",
				"💇",
				12,
				18,
				{ { "black", "preto", 1 }, { "brown", "castanho", 1 }, { "blond", "loiro", 1.1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"nail_polish",
				"personal",
				"shelf",
				"💅",
				36,
				6,
				{ { "red", "vermelho", 1 }, { "pink", "rosa", 1 }, { "clear", "base", 0.9 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"hair_gel",
				"personal",
				"shelf",
				"💇",
				24,
				8,
				{ { "strong", "forte", 1 }, { "extra", "extraforte", 1.15 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"dental_floss",
				"personal",
				"shelf",
				"🦷",
				36,
				6,
				{ { "25m", "25 m", 1 }, { "50m", "50 m", 1.7 } },
				{ B.vitalis, B.brisol }
			),
			fam(
				"pads",
				"personal",
				"shelf",
				"🧴",
				24,
				8,
				{ { "day", "dia", 1 }, { "night", "noturno", 1.2 } },
				{ B.vitalis, B.brisol }
			),
			fam(
				"cat_toy",
				"pet",
				"shelf",
				"🐱",
				24,
				8,
				{ { "mouse", "ratinho", 1 }, { "ball", "bolinha", 0.8 } },
				{ B.petuxa, B.ludo }
			),
			fam(
				"dog_bone",
				"pet",
				"shelf",
				"🦴",
				24,
				9,
				{ { "small", "pequeno", 1 }, { "large", "grande", 1.7 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_bowl",
				"pet",
				"shelf",
				"🥣",
				12,
				12,
				{ { "small", "pequeno", 1 }, { "large", "grande", 1.6 } },
				{ B.petuxa, B.limpax }
			),
			fam(
				"sticky_notes",
				"stationery",
				"shelf",
				"📝",
				36,
				5,
				{ { "yellow", "amarelo", 1 }, { "neon", "neon", 1.2 } },
				{ B.escriba, B.traco }
			),
			fam(
				"highlighter",
				"stationery",
				"shelf",
				"🖍",
				36,
				4,
				{ { "yellow", "amarelo", 1 }, { "green", "verde", 1 }, { "pink", "rosa", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"calculator",
				"stationery",
				"shelf",
				"🧮",
				12,
				22,
				{ { "basic", "simples", 1 }, { "science", "científica", 2.2 } },
				{ B.escriba, B.aurel }
			),
			fam(
				"backpack",
				"stationery",
				"shelf",
				"🎒",
				12,
				45,
				{ { "kids", "infantil", 1 }, { "teen", "juvenil", 1.4 } },
				{ B.escriba, B.brincalar }
			),
			fam(
				"doll",
				"toys",
				"shelf",
				"🧸",
				12,
				24,
				{ { "small", "pequena", 1 }, { "fashion", "fashion", 1.5 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"action_figure",
				"toys",
				"shelf",
				"🦸",
				12,
				22,
				{ { "hero", "herói", 1 }, { "robot", "robô", 1.1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"jump_rope",
				"toys",
				"shelf",
				"🎈",
				24,
				7,
				{ { "kids", "infantil", 1 }, { "pro", "profissional", 1.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"card_game",
				"toys",
				"shelf",
				"🃏",
				24,
				9,
				{ { "classic", "clássico", 1 }, { "family", "família", 1.4 } },
				{ B.ludo, B.brincalar }
			),
			fam(
				"sunscreen_kids",
				"pharmacy",
				"shelf",
				"🧴",
				12,
				24,
				{ { "fps30", "FPS 30", 1 }, { "fps50", "FPS 50", 1.2 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"antiseptic",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				9,
				{ { "spray", "spray", 1 }, { "liquid", "líquido", 0.9 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"eye_drops",
				"pharmacy",
				"shelf",
				"💧",
				24,
				14,
				{ { "10ml", "10 ml", 1 }, { "15ml", "15 ml", 1.4 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"ice_pack",
				"pharmacy",
				"shelf",
				"🧊",
				12,
				12,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.6 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"masks",
				"pharmacy",
				"shelf",
				"😷",
				24,
				8,
				{ { "10un", "10 un", 1 }, { "pff2", "PFF2", 2.2 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Mercearia, padaria, bebidas, frios, congelados, casa, higiene, pet, papelaria, brinquedos e farmácia (3ª leva).
		id = "L06",
		families = {
			fam(
				"polenta",
				"grocery",
				"shelf",
				"🌽",
				24,
				5,
				{ { "500g", "500 g", 1 }, { "instant", "instantânea", 1.2 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"risotto_rice",
				"grocery",
				"shelf",
				"🍚",
				12,
				14,
				{ { "1kg", "1 kg", 1 }, { "mushroom", "com funghi", 1.4 } },
				{ B.pratavio, B.aurel }
			),
			fam(
				"lasagna_sheets",
				"grocery",
				"shelf",
				"🍝",
				24,
				8,
				{ { "500g", "500 g", 1 }, { "egg", "com ovos", 1.2 } },
				{ B.pratavio, B.celia }
			),
			fam(
				"penne",
				"grocery",
				"shelf",
				"🍝",
				24,
				5,
				{ { "500g", "500 g", 1 }, { "whole", "integral", 1.2 } },
				{ B.pratavio, B.celia, B.quintal }
			),
			fam(
				"gnocchi",
				"grocery",
				"shelf",
				"🥔",
				12,
				9,
				{ { "500g", "500 g", 1 }, { "spinach", "espinafre", 1.15 } },
				{ B.pratavio, B.celia }
			),
			fam(
				"breadcrumbs",
				"grocery",
				"shelf",
				"🍞",
				24,
				5,
				{ { "250g", "250 g", 1 }, { "panko", "panko", 1.4 } },
				{ B.celia, B.fornalha }
			),
			fam(
				"cinnamon",
				"grocery",
				"shelf",
				"🌿",
				36,
				4,
				{ { "ground", "em pó", 1 }, { "stick", "em pau", 1.3 } },
				{ B.celia, B.ocaviva }
			),
			fam(
				"paprika",
				"grocery",
				"shelf",
				"🧂",
				36,
				4,
				{ { "sweet", "doce", 1 }, { "smoked", "defumada", 1.3 } },
				{ B.celia, B.fornalha }
			),
			fam(
				"cumin",
				"grocery",
				"shelf",
				"🌿",
				36,
				4,
				{ { "ground", "em pó", 1 }, { "seeds", "em grão", 1.2 } },
				{ B.celia, B.ocaviva }
			),
			fam(
				"bay_leaves",
				"grocery",
				"shelf",
				"🌿",
				36,
				3,
				{ { "10g", "10 g", 1 }, { "30g", "30 g", 2.6 } },
				{ B.celia, B.ocaviva }
			),
			fam(
				"broth_cubes",
				"grocery",
				"shelf",
				"🥫",
				48,
				2,
				{ { "chicken", "galinha", 1 }, { "beef", "carne", 1 }, { "veg", "legumes", 1 } },
				{ B.celia, B.nortense, B.quintal }
			),
			fam(
				"mushrooms_jar",
				"grocery",
				"shelf",
				"🍄",
				12,
				12,
				{ { "sliced", "fatiado", 1 }, { "whole", "inteiro", 1.2 } },
				{ B.pratavio, B.aurel }
			),
			fam(
				"pickles",
				"grocery",
				"shelf",
				"🥒",
				12,
				8,
				{ { "sliced", "rodelas", 1 }, { "whole", "inteiros", 1.1 } },
				{ B.pratavio, B.celia }
			),
			fam(
				"chickpea_can",
				"grocery",
				"shelf",
				"🥫",
				24,
				6,
				{ { "400g", "400 g", 1 }, { "salt_free", "sem sal", 1.1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"peach_can",
				"grocery",
				"shelf",
				"🍑",
				12,
				10,
				{ { "halves", "metades", 1 }, { "light", "light", 1.1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"pineapple_can",
				"grocery",
				"shelf",
				"🍍",
				12,
				10,
				{ { "slices", "rodelas", 1 }, { "chunks", "pedaços", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"granola",
				"grocery",
				"shelf",
				"🥣",
				12,
				12,
				{ { "traditional", "tradicional", 1 }, { "nuts", "castanhas", 1.3 } },
				{ B.ocaviva, B.vitalis, B.quintal }
			),
			fam("protein_bar", "grocery", "shelf", "💪", 36, 6, {
				{ "choco", "chocolate", 1 },
				{ "peanut", "amendoim", 1 },
				{ "coconut", "coco", 1 },
			}, { B.vitalis, B.bravana }),
			fam("filled_cookie", "grocery", "shelf", "🍪", 36, 3, {
				{ "choco", "chocolate", 1 },
				{ "strawberry", "morango", 1 },
				{ "lemon", "limão", 1 },
			}, { B.petuxa, B.quintal, B.bravana }),
			fam(
				"cornflakes_kids",
				"grocery",
				"shelf",
				"🥣",
				12,
				11,
				{ { "choco", "chocolate", 1 }, { "honey", "mel", 1 } },
				{ B.petuxa, B.celia }
			),
			fam(
				"toast_bread",
				"grocery",
				"shelf",
				"🍞",
				12,
				8,
				{ { "white", "tradicional", 1 }, { "whole", "integral", 1.15 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"hot_dog_buns",
				"grocery",
				"shelf",
				"🌭",
				12,
				6,
				{ { "6un", "6 un", 1 }, { "brioche", "brioche", 1.4 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"burger_buns",
				"grocery",
				"shelf",
				"🍔",
				12,
				7,
				{ { "4un", "4 un", 1 }, { "sesame", "com gergelim", 1.15 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"panettone",
				"grocery",
				"shelf",
				"🎂",
				12,
				24,
				{ { "fruit", "frutas", 1 }, { "choco", "gotas de chocolate", 1.1 } },
				{ B.fornalha, B.aurel, B.celia }
			),
			fam(
				"coconut_sweet",
				"grocery",
				"shelf",
				"🥥",
				36,
				3,
				{ { "white", "branca", 1 }, { "burnt", "queimada", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"flavored_water",
				"drinks",
				"fridge",
				"💧",
				12,
				4,
				{ { "lemon", "limão", 1 }, { "berry", "morango", 1 } },
				{ B.lumare, B.brisamar }
			),
			fam(
				"soy_drink",
				"drinks",
				"fridge",
				"🥛",
				12,
				7,
				{ { "plain", "original", 1 }, { "choco", "chocolate", 1.1 } },
				{ B.vitalis, B.ocaviva }
			),
			fam(
				"cashew_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				6,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 2.6, 6 } },
				{ B.lumare, B.ocaviva }
			),
			fam(
				"acerola_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				6,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 2.6, 6 } },
				{ B.lumare, B.ocaviva }
			),
			fam(
				"mate_tea",
				"drinks",
				"fridge",
				"🧉",
				12,
				5,
				{ { "lemon", "limão", 1 }, { "peach", "pêssego", 1 } },
				{ B.lumare, B.quintal, B.nortense }
			),
			fam(
				"chocolate_drink",
				"drinks",
				"fridge",
				"🍫",
				12,
				5,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 L", 3.4, 6 } },
				{ B.petuxa, B.celia }
			),
			fam(
				"cream_cheese_spread",
				"dairy",
				"fridge",
				"🧀",
				12,
				11,
				{ { "herbs", "ervas", 1 }, { "plain", "natural", 1 } },
				{ B.celia, B.aurel }
			),
			fam(
				"provolone",
				"dairy",
				"fridge",
				"🧀",
				12,
				16,
				{ { "sliced", "fatiado", 1 }, { "piece", "peça", 2, 6 } },
				{ B.pratavio, B.aurel }
			),
			fam(
				"brie",
				"dairy",
				"fridge",
				"🧀",
				12,
				26,
				{ { "125g", "125 g", 1 }, { "250g", "250 g", 1.8 } },
				{ B.aurel, B.pratavio }
			),
			fam("greek_yogurt", "dairy", "fridge", "🥛", 24, 6, {
				{ "plain", "natural", 1 },
				{ "honey", "mel", 1.1 },
				{ "berry", "frutas vermelhas", 1.1 },
			}, { B.celia, B.vitalis, B.nortense }),
			fam(
				"margarine",
				"dairy",
				"fridge",
				"🧈",
				12,
				6,
				{ { "250g", "250 g", 1 }, { "500g", "500 g", 1.8 } },
				{ B.celia, B.nortense, B.quintal }
			),
			fam(
				"mortadella",
				"dairy",
				"fridge",
				"🥓",
				12,
				10,
				{ { "sliced", "fatiada", 1 }, { "olive", "com azeitona", 1.1 } },
				{ B.fornalha, B.nortense, B.pratavio }
			),
			fam(
				"pepperoni",
				"dairy",
				"fridge",
				"🍕",
				12,
				16,
				{ { "sliced", "fatiado", 1 }, { "piece", "peça", 2, 6 } },
				{ B.fornalha, B.pratavio }
			),
			fam(
				"fresh_pasta",
				"dairy",
				"fridge",
				"🍝",
				12,
				12,
				{ { "tagliatelle", "talharim", 1 }, { "ravioli", "ravióli", 1.3 } },
				{ B.pratavio, B.aurel }
			),
			fam("ice_cream_tub", "frozen", "freezer", "🍨", 12, 22, {
				{ "vanilla", "creme", 1 },
				{ "choco", "chocolate", 1 },
				{ "neapolitan", "napolitano", 1 },
			}, { B.petuxa, B.celia, B.bravana }),
			fam("frozen_meals", "frozen", "freezer", "🍲", 12, 16, {
				{ "stroganoff", "estrogonofe", 1 },
				{ "feijoada", "feijoada", 1.1 },
				{ "chicken", "frango com legumes", 1 },
			}, { B.fornalha, B.celia, B.nortense }),
			fam(
				"frozen_pastry",
				"frozen",
				"freezer",
				"🥟",
				12,
				14,
				{ { "cheese", "queijo", 1 }, { "meat", "carne", 1.1 }, { "chicken", "frango", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"frozen_bread",
				"frozen",
				"freezer",
				"🥖",
				12,
				10,
				{ { "mini", "mini baguete", 1 }, { "garlic", "pão de alho", 1.2 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"frozen_broccoli",
				"frozen",
				"freezer",
				"🥦",
				12,
				10,
				{ { "300g", "300 g", 1 }, { "1kg", "1 kg", 2.6, 6 } },
				{ B.quintal, B.ocaviva }
			),
			fam(
				"frozen_berries",
				"frozen",
				"freezer",
				"🍓",
				12,
				16,
				{ { "mix", "mix", 1 }, { "blueberry", "mirtilo", 1.4 } },
				{ B.ocaviva, B.vitalis }
			),
			fam(
				"chicken_wings",
				"frozen",
				"freezer",
				"🍗",
				12,
				18,
				{ { "1kg", "1 kg", 1 }, { "seasoned", "temperada", 1.15 } },
				{ B.fornalha, B.nortense }
			),
			fam(
				"dish_rack",
				"household",
				"shelf",
				"🍴",
				12,
				28,
				{ { "simple", "simples", 1 }, { "double", "dupla", 1.6 } },
				{ B.limpax, B.aurel }
			),
			fam(
				"food_containers",
				"household",
				"shelf",
				"🥡",
				24,
				12,
				{ { "3un", "3 un", 1 }, { "glass", "de vidro", 2.2 } },
				{ B.limpax, B.aurel, B.brisol }
			),
			fam(
				"zip_bags",
				"household",
				"shelf",
				"👜",
				36,
				6,
				{ { "small", "pequeno", 1 }, { "large", "grande", 1.5 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"hangers",
				"household",
				"shelf",
				"🧥",
				24,
				8,
				{ { "plastic", "plástico", 1 }, { "velvet", "veludo", 1.8 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"extension_cord",
				"household",
				"shelf",
				"🔌",
				12,
				22,
				{ { "3m", "3 m", 1 }, { "5m", "5 m", 1.4 } },
				{ B.aurel, B.limpax }
			),
			fam(
				"flashlight",
				"household",
				"shelf",
				"🔦",
				12,
				24,
				{ { "small", "pequena", 1 }, { "led", "LED forte", 1.8 } },
				{ B.aurel, B.limpax }
			),
			fam(
				"umbrella",
				"household",
				"shelf",
				"🌂",
				12,
				26,
				{ { "compact", "compacto", 1 }, { "large", "grande", 1.5 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"bath_towel",
				"household",
				"shelf",
				"🛁",
				12,
				32,
				{ { "face", "rosto", 0.5 }, { "bath", "banho", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"sponge_bath",
				"personal",
				"shelf",
				"🧽",
				36,
				4,
				{ { "soft", "macia", 1 }, { "exfoliating", "esfoliante", 1.2 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"cotton_pads",
				"personal",
				"shelf",
				"⚪",
				36,
				5,
				{ { "round", "redondo", 1 }, { "square", "quadrado", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"hairbrush",
				"personal",
				"shelf",
				"💇",
				24,
				14,
				{ { "flat", "raquete", 1 }, { "round", "redonda", 1.2 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"hair_clips",
				"personal",
				"shelf",
				"🎀",
				36,
				5,
				{ { "clips", "presilhas", 1 }, { "ties", "elásticos", 0.8 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"makeup_remover",
				"personal",
				"shelf",
				"🧴",
				24,
				16,
				{ { "micellar", "água micelar", 1 }, { "wipes", "lenços", 0.8 } },
				{ B.aurel, B.vitalis }
			),
			fam(
				"perfume",
				"personal",
				"shelf",
				"🌸",
				12,
				60,
				{ { "50ml", "50 ml", 1 }, { "100ml", "100 ml", 1.7 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"talc",
				"personal",
				"shelf",
				"🧴",
				24,
				8,
				{ { "baby", "infantil", 1 }, { "foot", "para pés", 1.1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"hamster_food",
				"pet",
				"shelf",
				"🐹",
				12,
				9,
				{ { "500g", "500 g", 1 }, { "mix", "mix de sementes", 1.2 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_bed",
				"pet",
				"shelf",
				"💤",
				12,
				48,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.6 } },
				{ B.petuxa, B.aurel }
			),
			fam(
				"leash",
				"pet",
				"shelf",
				"🦮",
				24,
				16,
				{ { "short", "curta", 1 }, { "retractable", "retrátil", 2.2 } },
				{ B.petuxa, B.aurel }
			),
			fam(
				"glue_stick",
				"stationery",
				"shelf",
				"📎",
				48,
				3,
				{ { "10g", "10 g", 1 }, { "40g", "40 g", 2.6 } },
				{ B.escriba, B.traco }
			),
			fam(
				"colored_pencils",
				"stationery",
				"shelf",
				"🖍",
				24,
				9,
				{ { "12", "12 cores", 1 }, { "24", "24 cores", 1.8 } },
				{ B.escriba, B.traco, B.aurel }
			),
			fam(
				"crayons",
				"stationery",
				"shelf",
				"🖍",
				24,
				6,
				{ { "12", "12 cores", 1 }, { "jumbo", "jumbo", 1.4 } },
				{ B.escriba, B.brincalar }
			),
			fam(
				"envelopes",
				"stationery",
				"shelf",
				"📨",
				36,
				5,
				{ { "white", "branco", 1 }, { "kraft", "pardo", 1.1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"stapler",
				"stationery",
				"shelf",
				"📎",
				12,
				18,
				{ { "mini", "mini", 1 }, { "office", "escritório", 1.8 } },
				{ B.escriba, B.aurel }
			),
			fam(
				"puzzle_3d",
				"toys",
				"shelf",
				"🧩",
				12,
				28,
				{ { "castle", "castelo", 1 }, { "ship", "navio", 1.2 } },
				{ B.ludo, B.brincalar }
			),
			fam(
				"slime",
				"toys",
				"shelf",
				"🟢",
				36,
				6,
				{ { "glitter", "glitter", 1 }, { "glow", "brilha no escuro", 1.2 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"rubik",
				"toys",
				"shelf",
				"🎲",
				24,
				14,
				{ { "3x3", "3×3", 1 }, { "2x2", "2×2", 0.8 } },
				{ B.ludo, B.brincalar }
			),
			fam(
				"water_gun",
				"toys",
				"shelf",
				"💦",
				24,
				12,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"frisbee",
				"toys",
				"shelf",
				"🥏",
				24,
				8,
				{ { "classic", "clássico", 1 }, { "glow", "com luz", 1.5 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"heating_pad",
				"pharmacy",
				"shelf",
				"🔥",
				12,
				38,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.5 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"elastic_bandage",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				8,
				{ { "10cm", "10 cm", 1 }, { "15cm", "15 cm", 1.3 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"pill_box",
				"pharmacy",
				"shelf",
				"💊",
				24,
				9,
				{ { "week", "semanal", 1 }, { "daily", "diário", 0.6 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"repellent",
				"pharmacy",
				"shelf",
				"🦟",
				24,
				16,
				{ { "spray", "spray", 1 }, { "lotion", "loção", 0.9 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Lote L07: mercearia básica, bebidas, laticínios, congelados, limpeza, higiene, pet, papelaria, brinquedos e farmácia.
		id = "L07",
		families = {
			fam(
				"basmati_rice",
				"grocery",
				"shelf",
				"🍚",
				12,
				12,
				{ { "1kg", "1 kg", 1 }, { "2kg", "2 kg", 1.9 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"jasmine_rice",
				"grocery",
				"shelf",
				"🍚",
				12,
				11,
				{ { "1kg", "1 kg", 1 }, { "5kg", "5 kg", 4.6 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"red_beans",
				"grocery",
				"shelf",
				"🥫",
				24,
				8,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.9 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"white_beans",
				"grocery",
				"shelf",
				"🥫",
				24,
				8,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.9 } },
				{ B.quintal, B.nortense, B.lumare }
			),
			fam(
				"split_peas",
				"grocery",
				"shelf",
				"🥫",
				24,
				7,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"fusilli",
				"grocery",
				"shelf",
				"🍝",
				24,
				5,
				{ { "500g", "500 g", 1 }, { "whole", "integral", 1.2 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"farfalle",
				"grocery",
				"shelf",
				"🍝",
				24,
				6,
				{ { "500g", "500 g", 1 }, { "tricolor", "tricolor", 1.25 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"rice_noodles",
				"grocery",
				"shelf",
				"🍜",
				24,
				7,
				{ { "200g", "200 g", 1 }, { "400g", "400 g", 1.8 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"tomato_paste",
				"grocery",
				"shelf",
				"🍅",
				24,
				4,
				{ { "140g", "140 g", 1 }, { "340g", "340 g", 2 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"coconut_oil",
				"grocery",
				"shelf",
				"🥥",
				12,
				18,
				{ { "200ml", "200 ml", 1 }, { "500ml", "500 ml", 2.2 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"soy_oil",
				"grocery",
				"shelf",
				"🧴",
				20,
				8,
				{ { "900ml", "900 ml", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"sunflower_oil",
				"grocery",
				"shelf",
				"🧴",
				12,
				11,
				{ { "900ml", "900 ml", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"brown_sugar",
				"grocery",
				"shelf",
				"🧂",
				10,
				7,
				{ { "1kg", "1 kg", 1 }, { "organic", "orgânico", 1.4 } },
				{ B.quintal, B.nortense, B.lumare }
			),
			fam(
				"wheat_flour",
				"grocery",
				"shelf",
				"🍞",
				10,
				6,
				{ { "1kg", "1 kg", 1 }, { "whole", "integral", 1.3 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"tapioca_starch",
				"grocery",
				"shelf",
				"🍘",
				20,
				6,
				{ { "500g", "500 g", 1 }, { "sour", "polvilho azedo", 1.1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"corn_flour",
				"grocery",
				"shelf",
				"🌽",
				20,
				4,
				{ { "500g", "500 g", 1 }, { "flakes", "flocão", 1.1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"ground_coffee",
				"grocery",
				"shelf",
				"☕",
				20,
				16,
				{ { "250g", "250 g", 1 }, { "500g", "500 g", 1.9 }, { "extra", "extraforte", 1.1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"coffee_capsules",
				"grocery",
				"shelf",
				"☕",
				10,
				22,
				{ { "10un", "10 un", 1 }, { "decaf", "descafeinado", 1.1 } },
				{ B.bravana, B.aurel }
			),
			fam("herbal_tea", "grocery", "shelf", "🌿", 24, 6, {
				{ "chamomile", "camomila", 1 },
				{ "mint", "hortelã", 1 },
				{ "fennel", "erva-doce", 1 },
			}, { B.celia, B.pratavio }),
			fam(
				"cereal_bar_box",
				"grocery",
				"shelf",
				"🍫",
				12,
				12,
				{ { "3un", "3 un", 1 }, { "6un", "6 un", 1.9 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"rice_crackers",
				"grocery",
				"shelf",
				"🍘",
				24,
				6,
				{ { "plain", "tradicional", 1 }, { "seaweed", "alga", 1.2 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"cream_crackers",
				"grocery",
				"shelf",
				"🍪",
				24,
				4,
				{ { "200g", "200 g", 1 }, { "400g", "400 g", 1.8 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"cornstarch_cookie",
				"grocery",
				"shelf",
				"🍪",
				24,
				4,
				{ { "150g", "150 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"wafer_rolls",
				"grocery",
				"shelf",
				"🍫",
				24,
				5,
				{ { "chocolate", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.lumare, B.bravana }
			),
			fam("chocolate_bar", "grocery", "shelf", "🍫", 24, 6, {
				{ "milk", "ao leite", 1 },
				{ "dark", "meio amargo", 1.1 },
				{ "white", "branco", 1 },
			}, { B.lumare, B.bravana, B.ocaviva }),
			fam(
				"bonbons",
				"grocery",
				"shelf",
				"🍬",
				12,
				14,
				{ { "250g", "250 g", 1 }, { "box", "caixa sortida", 1.6 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"jelly_beans",
				"grocery",
				"shelf",
				"🍬",
				24,
				5,
				{ { "100g", "100 g", 1 }, { "sour", "azedinha", 1.1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"caramel_candy",
				"grocery",
				"shelf",
				"🍬",
				24,
				4,
				{ { "150g", "150 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"peanut_brittle",
				"grocery",
				"shelf",
				"🥜",
				24,
				4,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"dried_apricot",
				"grocery",
				"shelf",
				"🍑",
				24,
				12,
				{ { "100g", "100 g", 1 }, { "250g", "250 g", 2.3 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"dried_figs",
				"grocery",
				"shelf",
				"🍇",
				24,
				13,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"almonds",
				"grocery",
				"shelf",
				"🥜",
				24,
				15,
				{ { "100g", "100 g", 1 }, { "roasted", "torradas", 1.1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"brazil_nuts",
				"grocery",
				"shelf",
				"🥜",
				24,
				16,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"sunflower_seeds",
				"grocery",
				"shelf",
				"🥜",
				24,
				5,
				{ { "100g", "100 g", 1 }, { "salted", "salgada", 1.1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"flaxseed",
				"grocery",
				"shelf",
				"🌿",
				24,
				6,
				{ { "200g", "200 g", 1 }, { "golden", "dourada", 1.2 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"oat_bran",
				"grocery",
				"shelf",
				"🥣",
				24,
				6,
				{ { "200g", "200 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"muesli",
				"grocery",
				"shelf",
				"🥣",
				12,
				14,
				{ { "fruit", "com frutas", 1 }, { "nuts", "com castanhas", 1.15 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"instant_noodles",
				"grocery",
				"shelf",
				"🍜",
				30,
				2,
				{ { "chicken", "galinha", 1 }, { "beef", "carne", 1 }, { "veg", "legumes", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"instant_soup",
				"grocery",
				"shelf",
				"🍲",
				24,
				4,
				{ { "pea", "ervilha", 1 }, { "onion", "cebola", 1 }, { "corn", "milho", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"coconut_cream",
				"grocery",
				"shelf",
				"🥥",
				24,
				5,
				{ { "200ml", "200 ml", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_tomato",
				"grocery",
				"shelf",
				"🥫",
				24,
				6,
				{ { "whole", "pelado", 1 }, { "diced", "em cubos", 1.05 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"canned_beans",
				"grocery",
				"shelf",
				"🥫",
				24,
				6,
				{ { "black", "preto", 1 }, { "feijoada", "feijoada pronta", 1.8 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_sausage",
				"grocery",
				"shelf",
				"🥫",
				24,
				7,
				{ { "vienna", "viena", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_meat",
				"grocery",
				"shelf",
				"🥫",
				24,
				9,
				{ { "corned", "carne bovina", 1 }, { "pate", "patê", 0.8 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"pickled_peppers",
				"grocery",
				"shelf",
				"🥒",
				12,
				9,
				{ { "mild", "suave", 1 }, { "hot", "picante", 1.05 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"capers",
				"grocery",
				"shelf",
				"🥒",
				12,
				12,
				{ { "100g", "100 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"teriyaki_sauce",
				"grocery",
				"shelf",
				"🥢",
				12,
				10,
				{ { "150ml", "150 ml", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"worcestershire",
				"grocery",
				"shelf",
				"🥢",
				12,
				8,
				{ { "150ml", "150 ml", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"garlic_paste",
				"grocery",
				"shelf",
				"🧂",
				24,
				6,
				{ { "200g", "200 g", 1 }, { "herbs", "com ervas", 1.1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam("seasoning_mix", "grocery", "shelf", "🧂", 24, 3, {
				{ "garlic", "alho e sal", 1 },
				{ "meat", "para carnes", 1 },
				{ "chicken", "para frango", 1 },
			}, { B.celia, B.pratavio }),
			fam(
				"curry_powder",
				"grocery",
				"shelf",
				"🧂",
				24,
				7,
				{ { "50g", "50 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"turmeric",
				"grocery",
				"shelf",
				"🧂",
				24,
				6,
				{ { "50g", "50 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"black_pepper_mill",
				"grocery",
				"shelf",
				"🧂",
				12,
				14,
				{ { "mill", "moedor", 1 }, { "refill", "refil", 0.6 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"cake_frosting",
				"grocery",
				"shelf",
				"🧁",
				24,
				7,
				{ { "chocolate", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"yeast",
				"grocery",
				"shelf",
				"🍞",
				24,
				3,
				{ { "10g", "10 g", 1 }, { "125g", "125 g", 5 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"energy_drink",
				"drinks",
				"fridge",
				"🥤",
				24,
				8,
				{ { "250ml", "250 ml", 1 }, { "473ml", "473 ml", 1.7 }, { "zero", "zero", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"sparkling_water",
				"drinks",
				"fridge",
				"💧",
				24,
				3,
				{ { "500ml", "500 ml", 1 }, { "lemon", "limão", 1.1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"mineral_water",
				"drinks",
				"shelf",
				"💧",
				12,
				2,
				{ { "500ml", "500 ml", 1 }, { "1_5l", "1,5 l", 1.6 }, { "5l", "5 l", 3.5 } },
				{ B.brisamar, B.lumare, B.bravana, B.nortense }
			),
			fam(
				"cola_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				6,
				{ { "350ml", "lata", 1 }, { "2l", "2 l", 2.2 }, { "zero", "zero lata", 1 } },
				{ B.lumare, B.bravana, B.nortense }
			),
			fam(
				"guarana_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "lata", 1 }, { "2l", "2 l", 2.1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"lemon_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "lata", 1 }, { "2l", "2 l", 2.1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"coconut_drink",
				"drinks",
				"fridge",
				"🥥",
				12,
				7,
				{ { "1l", "1 l", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"isotonic_powder",
				"drinks",
				"shelf",
				"🥤",
				24,
				4,
				{ { "orange", "laranja", 1 }, { "lemon", "limão", 1 } },
				{ B.bravana, B.nortense }
			),
			fam("yogurt_cup", "dairy", "fridge", "🥛", 24, 3, {
				{ "strawberry", "morango", 1 },
				{ "plain", "natural", 1 },
				{ "peach", "pêssego", 1 },
			}, { B.celia, B.quintal, B.ocaviva }),
			fam(
				"cream_cheese_light",
				"dairy",
				"fridge",
				"🧀",
				12,
				9,
				{ { "150g", "150 g", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"goat_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				22,
				{ { "150g", "150 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"gorgonzola",
				"dairy",
				"fridge",
				"🧀",
				12,
				20,
				{ { "150g", "150 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"minas_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "fresh", "frescal", 1 }, { "cured", "meia cura", 1.3 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"sour_cream",
				"dairy",
				"fridge",
				"🥛",
				12,
				7,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"lactose_free_milk",
				"dairy",
				"shelf",
				"🥛",
				12,
				7,
				{ { "1l", "1 l", 1 }, { "skim", "desnatado", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"chocolate_milk",
				"dairy",
				"fridge",
				"🍫",
				24,
				3,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 l", 3.6 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam("frozen_pizza", "frozen", "freezer", "🍕", 12, 16, {
				{ "mozzarella", "muçarela", 1 },
				{ "pepperoni", "calabresa", 1.05 },
				{ "chicken", "frango", 1.05 },
			}, { B.brisamar, B.nortense, B.quintal }),
			fam(
				"frozen_lasagna",
				"frozen",
				"freezer",
				"🍝",
				12,
				18,
				{ { "bolo", "bolonhesa", 1 }, { "4cheese", "4 queijos", 1.1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_shrimp",
				"frozen",
				"freezer",
				"🦐",
				12,
				35,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_corn",
				"frozen",
				"freezer",
				"🌽",
				24,
				6,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_peas",
				"frozen",
				"freezer",
				"🟢",
				24,
				6,
				{ { "300g", "300 g", 1 } },
				{ B.nortense, B.quintal }
			),
			fam(
				"ice_cream_cone",
				"frozen",
				"freezer",
				"🍨",
				24,
				5,
				{ { "choc", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"acai_bowl",
				"frozen",
				"freezer",
				"🍨",
				12,
				14,
				{ { "500ml", "500 ml", 1 }, { "granola", "com granola", 1.2 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"fish_sticks",
				"frozen",
				"freezer",
				"🐟",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"dish_soap",
				"household",
				"shelf",
				"🧴",
				24,
				3,
				{ { "500ml", "500 ml", 1 }, { "lemon", "limão", 1 }, { "neutral", "neutro", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"multipurpose",
				"household",
				"shelf",
				"🧴",
				12,
				6,
				{ { "500ml", "500 ml", 1 }, { "lavender", "lavanda", 1.05 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"bathroom_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				9,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"furniture_polish",
				"household",
				"shelf",
				"🧴",
				12,
				9,
				{ { "200ml", "200 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"fabric_spray",
				"household",
				"shelf",
				"💦",
				12,
				12,
				{ { "300ml", "300 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"stain_remover",
				"household",
				"shelf",
				"🧴",
				12,
				14,
				{ { "liquid", "líquido", 1 }, { "powder", "em pó", 0.9 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"dish_cloth",
				"household",
				"shelf",
				"🧽",
				24,
				5,
				{ { "3un", "3 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"mop_refill",
				"household",
				"shelf",
				"🧽",
				12,
				15,
				{ { "cotton", "algodão", 1 }, { "micro", "microfibra", 1.3 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"broom",
				"household",
				"shelf",
				"🧽",
				6,
				22,
				{ { "soft", "macia", 1 }, { "hard", "dura", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"clothespins",
				"household",
				"shelf",
				"🧺",
				24,
				5,
				{ { "12un", "12 un", 1 }, { "24un", "24 un", 1.8 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"led_bulb",
				"household",
				"shelf",
				"💡",
				12,
				12,
				{ { "9w", "9 W", 1 }, { "15w", "15 W", 1.4 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"mosquito_coil",
				"household",
				"shelf",
				"🦟",
				24,
				6,
				{ { "10un", "10 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"face_wash",
				"personal",
				"shelf",
				"🧴",
				12,
				16,
				{ { "gel", "gel", 1 }, { "oily", "pele oleosa", 1.1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"dry_shampoo",
				"personal",
				"shelf",
				"🧴",
				12,
				22,
				{ { "150ml", "150 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"hair_mask",
				"personal",
				"shelf",
				"🧴",
				12,
				18,
				{ { "300g", "300 g", 1 }, { "repair", "reparação", 1.1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"shaving_foam",
				"personal",
				"shelf",
				"🧴",
				12,
				12,
				{ { "200ml", "200 ml", 1 }, { "sensitive", "pele sensível", 1.1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"cotton_balls",
				"personal",
				"shelf",
				"⚪",
				24,
				4,
				{ { "50g", "50 g", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"intimate_soap",
				"personal",
				"shelf",
				"🧼",
				12,
				11,
				{ { "200ml", "200 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"baby_shampoo",
				"personal",
				"shelf",
				"🍼",
				12,
				14,
				{ { "200ml", "200 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"baby_wipes",
				"personal",
				"shelf",
				"🍼",
				24,
				9,
				{ { "50un", "50 un", 1 }, { "100un", "100 un", 1.8 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"cat_treats",
				"pet",
				"shelf",
				"🐱",
				24,
				7,
				{ { "salmon", "salmão", 1 }, { "chicken", "frango", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"puppy_food",
				"pet",
				"shelf",
				"🐶",
				6,
				42,
				{ { "1kg", "1 kg", 1 }, { "3kg", "3 kg", 2.8 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_wipes",
				"pet",
				"shelf",
				"🐶",
				24,
				12,
				{ { "50un", "50 un", 1 } },
				{ B.petuxa }
			),
			fam(
				"aquarium_gravel",
				"pet",
				"shelf",
				"🐠",
				12,
				14,
				{ { "1kg", "1 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_toy_rope",
				"pet",
				"shelf",
				"🦴",
				12,
				12,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.4 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"ruler",
				"stationery",
				"shelf",
				"📝",
				24,
				3,
				{ { "30cm", "30 cm", 1 }, { "50cm", "50 cm", 1.5 } },
				{ B.escriba, B.traco }
			),
			fam(
				"ring_binder",
				"stationery",
				"shelf",
				"📁",
				12,
				15,
				{ { "a4", "A4", 1 }, { "slim", "fina", 0.8 } },
				{ B.escriba, B.traco }
			),
			fam(
				"printer_paper",
				"stationery",
				"shelf",
				"📝",
				10,
				28,
				{ { "500sh", "500 folhas", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"correction_pen",
				"stationery",
				"shelf",
				"📝",
				24,
				5,
				{ { "pen", "caneta", 1 }, { "tape", "fita", 1.3 } },
				{ B.escriba, B.traco }
			),
			fam(
				"pencil_case",
				"stationery",
				"shelf",
				"🎒",
				12,
				18,
				{ { "single", "simples", 1 }, { "double", "duplo", 1.5 } },
				{ B.escriba, B.traco }
			),
			fam(
				"sharpener",
				"stationery",
				"shelf",
				"📝",
				24,
				3,
				{ { "single", "simples", 1 }, { "box", "com depósito", 1.8 } },
				{ B.escriba, B.traco }
			),
			fam(
				"watercolor",
				"stationery",
				"shelf",
				"🎨",
				12,
				16,
				{ { "12c", "12 cores", 1 }, { "24c", "24 cores", 1.8 } },
				{ B.escriba, B.traco }
			),
			fam(
				"modeling_clay",
				"toys",
				"shelf",
				"🎨",
				24,
				6,
				{ { "6c", "6 cores", 1 }, { "12c", "12 cores", 1.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"building_bricks",
				"toys",
				"shelf",
				"🧱",
				6,
				45,
				{ { "100pc", "100 peças", 1 }, { "300pc", "300 peças", 2.4 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"dinosaur",
				"toys",
				"shelf",
				"🧸",
				12,
				25,
				{ { "small", "pequeno", 1 }, { "large", "grande", 1.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"memory_game",
				"toys",
				"shelf",
				"🎲",
				12,
				22,
				{ { "animals", "animais", 1 }, { "letters", "letras", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"domino",
				"toys",
				"shelf",
				"🎲",
				12,
				14,
				{ { "28pc", "28 peças", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"soap_bubbles",
				"toys",
				"shelf",
				"🎈",
				24,
				4,
				{ { "60ml", "60 ml", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"bouncy_ball",
				"toys",
				"shelf",
				"⚽",
				24,
				4,
				{ { "small", "pequena", 1 }, { "glow", "que brilha", 1.4 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"painkiller",
				"pharmacy",
				"shelf",
				"💊",
				24,
				8,
				{ { "10tab", "10 comp.", 1 }, { "20tab", "20 comp.", 1.8 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"antacid",
				"pharmacy",
				"shelf",
				"💊",
				24,
				9,
				{ { "tablets", "pastilhas", 1 }, { "sachet", "sachê", 1.1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"nasal_spray",
				"pharmacy",
				"shelf",
				"💧",
				12,
				14,
				{ { "saline", "soro", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"cough_syrup",
				"pharmacy",
				"shelf",
				"💊",
				12,
				18,
				{ { "adult", "adulto", 1 }, { "kids", "infantil", 0.9 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"zinc",
				"pharmacy",
				"shelf",
				"💊",
				12,
				22,
				{ { "30cap", "30 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"omega3",
				"pharmacy",
				"shelf",
				"💊",
				12,
				35,
				{ { "60cap", "60 cáps.", 1 }, { "120cap", "120 cáps.", 1.8 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"collagen",
				"pharmacy",
				"shelf",
				"💊",
				12,
				48,
				{ { "powder", "em pó", 1 }, { "caps", "cápsulas", 0.9 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"rehydration",
				"pharmacy",
				"shelf",
				"💧",
				24,
				6,
				{ { "sachet", "sachê", 1 }, { "ready", "pronto", 1.4 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"glucose_strips",
				"pharmacy",
				"shelf",
				"🩺",
				12,
				40,
				{ { "50un", "50 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Lote L08: salgadinhos, doces, chás, cereais, confeitaria, conservas, temperos, bebidas, queijos, congelados, casa, cuidados pessoais, pet, papelaria, brinquedos e farmácia.
		id = "L08",
		families = {
			fam(
				"parboiled_rice",
				"grocery",
				"shelf",
				"🍚",
				10,
				6,
				{ { "1kg", "1 kg", 1 }, { "5kg", "5 kg", 4.6 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"wild_rice",
				"grocery",
				"shelf",
				"🍚",
				12,
				18,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"pinto_beans",
				"grocery",
				"shelf",
				"🥫",
				24,
				8,
				{ { "1kg", "1 kg", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"black_eyed_peas",
				"grocery",
				"shelf",
				"🥫",
				24,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"macaroni",
				"grocery",
				"shelf",
				"🍝",
				24,
				4,
				{ { "500g", "500 g", 1 }, { "egg", "com ovos", 1.2 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"rice_pasta",
				"grocery",
				"shelf",
				"🍝",
				24,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"pizza_dough",
				"grocery",
				"shelf",
				"🍕",
				12,
				9,
				{ { "2un", "2 un", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"pastry_dough",
				"grocery",
				"shelf",
				"🥟",
				12,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"tortilla_chips",
				"grocery",
				"shelf",
				"🌮",
				24,
				8,
				{ { "200g", "200 g", 1 }, { "spicy", "picante", 1.1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"potato_sticks",
				"grocery",
				"shelf",
				"🍟",
				24,
				6,
				{ { "100g", "100 g", 1 }, { "400g", "400 g", 3.3 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"cheese_puffs",
				"grocery",
				"shelf",
				"🧀",
				24,
				4,
				{ { "100g", "100 g", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"pork_rinds",
				"grocery",
				"shelf",
				"🥓",
				24,
				6,
				{ { "80g", "80 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"salted_peanuts",
				"grocery",
				"shelf",
				"🥜",
				24,
				4,
				{ { "150g", "150 g", 1 }, { "japanese", "japonês", 1.1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"trail_mix",
				"grocery",
				"shelf",
				"🥜",
				24,
				11,
				{ { "150g", "150 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"dates",
				"grocery",
				"shelf",
				"🍇",
				24,
				14,
				{ { "200g", "200 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"prunes",
				"grocery",
				"shelf",
				"🍇",
				24,
				10,
				{ { "200g", "200 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"banana_chips",
				"grocery",
				"shelf",
				"🥭",
				24,
				7,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"coconut_candy",
				"grocery",
				"shelf",
				"🥥",
				24,
				4,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"guava_paste",
				"grocery",
				"shelf",
				"🍬",
				12,
				8,
				{ { "300g", "300 g", 1 }, { "600g", "600 g", 1.8 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"milk_jam",
				"grocery",
				"shelf",
				"🍯",
				12,
				10,
				{ { "400g", "400 g", 1 }, { "coconut", "com coco", 1.1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"chocolate_spread",
				"grocery",
				"shelf",
				"🍫",
				12,
				14,
				{ { "350g", "350 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"maple_syrup",
				"grocery",
				"shelf",
				"🍯",
				12,
				24,
				{ { "250ml", "250 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"agave",
				"grocery",
				"shelf",
				"🍯",
				12,
				20,
				{ { "330g", "330 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"sweetener",
				"grocery",
				"shelf",
				"🧂",
				24,
				8,
				{ { "liquid", "líquido", 1 }, { "powder", "em pó", 1.1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"cocoa_powder",
				"grocery",
				"shelf",
				"🍫",
				12,
				16,
				{ { "200g", "200 g", 1 }, { "50", "50% cacau", 1.3 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"coffee_filter",
				"grocery",
				"shelf",
				"☕",
				24,
				4,
				{ { "102", "nº 102", 1 }, { "103", "nº 103", 1.1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"cappuccino_mix",
				"grocery",
				"shelf",
				"☕",
				12,
				12,
				{ { "200g", "200 g", 1 }, { "vanilla", "baunilha", 1.1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"green_tea",
				"grocery",
				"shelf",
				"🌿",
				24,
				7,
				{ { "box", "caixa", 1 }, { "lemon", "com limão", 1.05 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"black_tea",
				"grocery",
				"shelf",
				"🌿",
				24,
				6,
				{ { "box", "caixa", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"hibiscus_tea",
				"grocery",
				"shelf",
				"🌸",
				24,
				7,
				{ { "box", "caixa", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"corn_cereal_honey",
				"grocery",
				"shelf",
				"🥣",
				12,
				12,
				{ { "300g", "300 g", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"chocolate_cereal",
				"grocery",
				"shelf",
				"🥣",
				12,
				13,
				{ { "300g", "300 g", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"rolled_oats",
				"grocery",
				"shelf",
				"🥣",
				24,
				7,
				{ { "thick", "flocos grossos", 1 }, { "fine", "flocos finos", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"rice_flour",
				"grocery",
				"shelf",
				"🍚",
				12,
				8,
				{ { "1kg", "1 kg", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"almond_flour",
				"grocery",
				"shelf",
				"🥜",
				12,
				28,
				{ { "200g", "200 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"chocolate_chips",
				"grocery",
				"shelf",
				"🍫",
				24,
				9,
				{ { "150g", "150 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"vanilla_extract",
				"grocery",
				"shelf",
				"🧂",
				12,
				12,
				{ { "30ml", "30 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"food_coloring",
				"grocery",
				"shelf",
				"🎨",
				24,
				5,
				{ { "gel", "gel", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"canned_peaches",
				"grocery",
				"shelf",
				"🍑",
				12,
				12,
				{ { "450g", "450 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"canned_figs",
				"grocery",
				"shelf",
				"🍇",
				12,
				14,
				{ { "400g", "400 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"canned_mackerel",
				"grocery",
				"shelf",
				"🐟",
				24,
				8,
				{ { "oil", "em óleo", 1 }, { "tomato", "com tomate", 1.05 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"canned_salmon",
				"grocery",
				"shelf",
				"🐟",
				24,
				16,
				{ { "170g", "170 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"ready_feijoada",
				"grocery",
				"shelf",
				"🍲",
				12,
				18,
				{ { "430g", "430 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"ready_soup",
				"grocery",
				"shelf",
				"🍲",
				12,
				9,
				{ { "chicken", "canja", 1 }, { "veg", "legumes", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"pasta_sauce_white",
				"grocery",
				"shelf",
				"🍝",
				24,
				7,
				{ { "200g", "200 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"pepper_sauce",
				"grocery",
				"shelf",
				"🔥",
				24,
				6,
				{ { "mild", "suave", 1 }, { "hot", "forte", 1.05 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"sesame_oil",
				"grocery",
				"shelf",
				"🧴",
				12,
				16,
				{ { "100ml", "100 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"balsamic_vinegar",
				"grocery",
				"shelf",
				"🧴",
				12,
				18,
				{ { "250ml", "250 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"lemon_juice",
				"grocery",
				"shelf",
				"🍋",
				24,
				5,
				{ { "500ml", "500 ml", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"smoked_paprika",
				"grocery",
				"shelf",
				"🧂",
				24,
				8,
				{ { "50g", "50 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"garlic_flakes",
				"grocery",
				"shelf",
				"🧂",
				24,
				7,
				{ { "50g", "50 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"parsley_dried",
				"grocery",
				"shelf",
				"🌿",
				24,
				5,
				{ { "10g", "10 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"chimichurri",
				"grocery",
				"shelf",
				"🌿",
				24,
				6,
				{ { "30g", "30 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"kombucha",
				"drinks",
				"fridge",
				"🥤",
				12,
				12,
				{ { "ginger", "gengibre", 1 }, { "berry", "frutas vermelhas", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"tonic_water",
				"drinks",
				"fridge",
				"💧",
				12,
				5,
				{ { "350ml", "lata", 1 }, { "zero", "zero", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"cashew_drink",
				"drinks",
				"fridge",
				"🥤",
				12,
				9,
				{ { "1l", "1 l", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"passion_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "lata", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"orange_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "lata", 1 }, { "2l", "2 l", 2.1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"grape_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				5,
				{ { "350ml", "lata", 1 }, { "2l", "2 l", 2.1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"acai_drink",
				"drinks",
				"fridge",
				"🥤",
				12,
				10,
				{ { "1l", "1 l", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"watermelon_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				9,
				{ { "1l", "1 l", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"tangerine_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				9,
				{ { "1l", "1 l", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"matcha_drink",
				"drinks",
				"fridge",
				"🥤",
				12,
				11,
				{ { "300ml", "300 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"protein_shake",
				"drinks",
				"fridge",
				"💪",
				12,
				14,
				{ { "chocolate", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"cold_coffee_can",
				"drinks",
				"fridge",
				"☕",
				12,
				9,
				{ { "latte", "latte", 1 }, { "mocha", "mocha", 1.05 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"kids_yogurt",
				"dairy",
				"fridge",
				"🥛",
				24,
				3,
				{ { "strawberry", "morango", 1 }, { "banana", "banana", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"skyr",
				"dairy",
				"fridge",
				"🥛",
				12,
				8,
				{ { "plain", "natural", 1 }, { "berry", "frutas vermelhas", 1.1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"whipped_cream",
				"dairy",
				"fridge",
				"🍰",
				12,
				12,
				{ { "spray", "spray", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"heavy_cream",
				"dairy",
				"fridge",
				"🥛",
				12,
				9,
				{ { "200ml", "200 ml", 1 }, { "1l", "1 l", 4.2 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"cheddar",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "sliced", "fatiado", 1 }, { "block", "peça", 1.4 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"gouda",
				"dairy",
				"fridge",
				"🧀",
				12,
				18,
				{ { "sliced", "fatiado", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"coalho_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				15,
				{ { "skewer", "espeto", 1 }, { "block", "peça", 1.3 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"butter_salted",
				"dairy",
				"fridge",
				"🧈",
				12,
				12,
				{ { "200g", "200 g", 1 }, { "500g", "500 g", 2.3 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"ghee",
				"dairy",
				"shelf",
				"🧈",
				12,
				28,
				{ { "200g", "200 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"custard_cup",
				"dairy",
				"fridge",
				"🍮",
				24,
				4,
				{ { "chocolate", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"frozen_cheesebread",
				"frozen",
				"freezer",
				"🧀",
				12,
				16,
				{ { "400g", "400 g", 1 }, { "1kg", "1 kg", 2.3 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_coxinha",
				"frozen",
				"freezer",
				"🍗",
				12,
				18,
				{ { "25un", "25 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_kibbeh",
				"frozen",
				"freezer",
				"🍖",
				12,
				17,
				{ { "25un", "25 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_burger",
				"frozen",
				"freezer",
				"🍔",
				12,
				16,
				{ { "4un", "4 un", 1 }, { "chicken", "de frango", 0.9 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_spinach",
				"frozen",
				"freezer",
				"🥦",
				24,
				7,
				{ { "300g", "300 g", 1 } },
				{ B.nortense, B.quintal }
			),
			fam(
				"frozen_mango",
				"frozen",
				"freezer",
				"🥭",
				24,
				10,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"ice_sandwich",
				"frozen",
				"freezer",
				"🍨",
				24,
				6,
				{ { "vanilla", "baunilha", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_yogurt",
				"frozen",
				"freezer",
				"🍨",
				12,
				15,
				{ { "500ml", "500 ml", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_tapioca",
				"frozen",
				"freezer",
				"🥞",
				12,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.nortense, B.quintal }
			),
			fam(
				"dish_sponge_steel",
				"household",
				"shelf",
				"🧽",
				24,
				4,
				{ { "2un", "2 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"oven_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				14,
				{ { "300ml", "300 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"toilet_blocks",
				"household",
				"shelf",
				"🧴",
				24,
				6,
				{ { "pine", "pinho", 1 }, { "lavender", "lavanda", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"dishwasher_tabs",
				"household",
				"shelf",
				"🧼",
				12,
				32,
				{ { "30un", "30 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"baking_paper",
				"household",
				"shelf",
				"🧻",
				24,
				7,
				{ { "7m", "7,5 m", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"freezer_bags",
				"household",
				"shelf",
				"🧊",
				24,
				6,
				{ { "2l", "2 l", 1 }, { "5l", "5 l", 1.4 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"aroma_diffuser",
				"household",
				"shelf",
				"🌸",
				12,
				26,
				{ { "vanilla", "baunilha", 1 }, { "citrus", "cítrico", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"scented_candle",
				"household",
				"shelf",
				"🔥",
				12,
				22,
				{ { "small", "pequena", 1 }, { "large", "grande", 1.8 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"bucket",
				"household",
				"shelf",
				"🧺",
				6,
				18,
				{ { "10l", "10 l", 1 }, { "20l", "20 l", 1.6 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"laundry_basket",
				"household",
				"shelf",
				"🧺",
				6,
				34,
				{ { "40l", "40 l", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"ziploc_food",
				"household",
				"shelf",
				"🍴",
				12,
				15,
				{ { "3un", "3 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"hand_soap_refill",
				"personal",
				"shelf",
				"🧼",
				12,
				9,
				{ { "refill", "refil", 1 }, { "pump", "com válvula", 1.3 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"body_scrub",
				"personal",
				"shelf",
				"🧴",
				12,
				19,
				{ { "200g", "200 g", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"micellar_water",
				"personal",
				"shelf",
				"💧",
				12,
				24,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"face_moisturizer",
				"personal",
				"shelf",
				"🧴",
				12,
				32,
				{ { "50g", "50 g", 1 }, { "spf", "com FPS", 1.2 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_oil",
				"personal",
				"shelf",
				"💧",
				12,
				22,
				{ { "60ml", "60 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"leave_in",
				"personal",
				"shelf",
				"🧴",
				12,
				18,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"aftershave",
				"personal",
				"shelf",
				"🧴",
				12,
				24,
				{ { "100ml", "100 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"foot_cream",
				"personal",
				"shelf",
				"🧴",
				12,
				16,
				{ { "100g", "100 g", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"nail_file",
				"personal",
				"shelf",
				"💅",
				24,
				4,
				{ { "2un", "2 un", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"hair_ties",
				"personal",
				"shelf",
				"🎀",
				24,
				5,
				{ { "10un", "10 un", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"mascara",
				"personal",
				"shelf",
				"💄",
				12,
				28,
				{ { "black", "preto", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"bird_cage_sand",
				"pet",
				"shelf",
				"🐦",
				12,
				8,
				{ { "1kg", "1 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"rabbit_food",
				"pet",
				"shelf",
				"🐹",
				12,
				16,
				{ { "500g", "500 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"senior_dog_food",
				"pet",
				"shelf",
				"🐶",
				6,
				48,
				{ { "1kg", "1 kg", 1 }, { "3kg", "3 kg", 2.8 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"wet_dog_food",
				"pet",
				"shelf",
				"🐶",
				24,
				5,
				{ { "beef", "carne", 1 }, { "chicken", "frango", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"wet_cat_food",
				"pet",
				"shelf",
				"🐱",
				24,
				4,
				{ { "fish", "peixe", 1 }, { "chicken", "frango", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"flea_collar",
				"pet",
				"shelf",
				"🐶",
				12,
				38,
				{ { "dog", "cão", 1 }, { "cat", "gato", 0.9 } },
				{ B.petuxa }
			),
			fam(
				"scratching_post",
				"pet",
				"shelf",
				"🐱",
				6,
				55,
				{ { "small", "pequeno", 1 } },
				{ B.petuxa }
			),
			fam(
				"poster_board",
				"stationery",
				"shelf",
				"📝",
				24,
				4,
				{ { "white", "branca", 1 }, { "color", "colorida", 1.1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"crepe_paper",
				"stationery",
				"shelf",
				"🎀",
				24,
				3,
				{ { "roll", "rolo", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"gel_pen",
				"stationery",
				"shelf",
				"📝",
				24,
				5,
				{ { "black", "preta", 1 }, { "color", "colorida", 1.1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"whiteboard_marker",
				"stationery",
				"shelf",
				"📝",
				24,
				6,
				{ { "black", "preto", 1 }, { "4c", "4 cores", 3.6 } },
				{ B.escriba, B.traco }
			),
			fam(
				"clips_box",
				"stationery",
				"shelf",
				"📎",
				24,
				4,
				{ { "100un", "100 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"label_sticker",
				"stationery",
				"shelf",
				"📝",
				24,
				6,
				{ { "sheet", "folha", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"agenda",
				"stationery",
				"shelf",
				"📒",
				12,
				28,
				{ { "2027", "2027", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"drawing_compass",
				"stationery",
				"shelf",
				"📝",
				24,
				9,
				{ { "metal", "metal", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"toy_kitchen",
				"toys",
				"shelf",
				"🧸",
				6,
				85,
				{ { "set", "conjunto", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_train",
				"toys",
				"shelf",
				"🚗",
				6,
				60,
				{ { "set", "conjunto", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"magnetic_tiles",
				"toys",
				"shelf",
				"🧱",
				6,
				90,
				{ { "40pc", "40 peças", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"finger_paint",
				"toys",
				"shelf",
				"🎨",
				12,
				12,
				{ { "6c", "6 cores", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"spinning_top",
				"toys",
				"shelf",
				"🎲",
				24,
				6,
				{ { "wood", "madeira", 1 }, { "led", "com luz", 1.6 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"card_trading",
				"toys",
				"shelf",
				"🃏",
				24,
				8,
				{ { "pack", "envelope", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"sand_toys",
				"toys",
				"shelf",
				"🎈",
				12,
				18,
				{ { "set", "conjunto", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"antiallergic",
				"pharmacy",
				"shelf",
				"💊",
				24,
				12,
				{ { "10tab", "10 comp.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"muscle_rub",
				"pharmacy",
				"shelf",
				"💊",
				12,
				16,
				{ { "gel", "gel", 1 }, { "spray", "spray", 1.2 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"ear_drops",
				"pharmacy",
				"shelf",
				"💧",
				12,
				14,
				{ { "10ml", "10 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"magnesium",
				"pharmacy",
				"shelf",
				"💊",
				12,
				24,
				{ { "60cap", "60 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"iron_supplement",
				"pharmacy",
				"shelf",
				"💊",
				12,
				20,
				{ { "30cap", "30 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"probiotic",
				"pharmacy",
				"shelf",
				"💊",
				12,
				38,
				{ { "10cap", "10 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"pregnancy_test",
				"pharmacy",
				"shelf",
				"🩺",
				12,
				18,
				{ { "1un", "1 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"bp_monitor",
				"pharmacy",
				"shelf",
				"🩺",
				6,
				140,
				{ { "wrist", "de pulso", 1 }, { "arm", "de braço", 1.3 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"nebulizer_mask",
				"pharmacy",
				"shelf",
				"😷",
				12,
				22,
				{ { "adult", "adulto", 1 }, { "kids", "infantil", 1 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Lote L09: cozinha oriental e árabe, snacks, confeitaria, castanhas, especiarias, conservas, bebidas, queijos, congelados, casa, cuidados pessoais, pet, papelaria, brinquedos e farmácia.
		id = "L09",
		families = {
			fam(
				"arborio_rice",
				"grocery",
				"shelf",
				"🍚",
				12,
				16,
				{ { "1kg", "1 kg", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"sticky_rice",
				"grocery",
				"shelf",
				"🍚",
				12,
				13,
				{ { "1kg", "1 kg", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"nori",
				"grocery",
				"shelf",
				"🍘",
				24,
				12,
				{ { "10fl", "10 folhas", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"miso",
				"grocery",
				"shelf",
				"🍲",
				12,
				16,
				{ { "300g", "300 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"tahini",
				"grocery",
				"shelf",
				"🥜",
				12,
				22,
				{ { "250g", "250 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"hummus",
				"grocery",
				"fridge",
				"🥫",
				12,
				12,
				{ { "200g", "200 g", 1 }, { "pepper", "com pimentão", 1.1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"ramen_kit",
				"grocery",
				"shelf",
				"🍜",
				24,
				6,
				{ { "miso", "missô", 1 }, { "shoyu", "shoyu", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"couscous_moroccan",
				"grocery",
				"shelf",
				"🍲",
				12,
				11,
				{ { "500g", "500 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"corn_flakes_cuscuz",
				"grocery",
				"shelf",
				"🌽",
				24,
				4,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"sago",
				"grocery",
				"shelf",
				"🍡",
				24,
				6,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"hominy",
				"grocery",
				"shelf",
				"🌽",
				24,
				5,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"popcorn_kernels",
				"grocery",
				"shelf",
				"🍿",
				24,
				5,
				{ { "500g", "500 g", 1 }, { "micro", "de micro-ondas", 1.3 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"caramel_popcorn",
				"grocery",
				"shelf",
				"🍿",
				24,
				6,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"rice_snack",
				"grocery",
				"shelf",
				"🍘",
				24,
				5,
				{ { "cheese", "queijo", 1 }, { "bbq", "churrasco", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"seaweed_snack",
				"grocery",
				"shelf",
				"🍘",
				24,
				7,
				{ { "5g", "5 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"veggie_chips",
				"grocery",
				"shelf",
				"🥔",
				24,
				9,
				{ { "beet", "beterraba", 1 }, { "sweet", "batata-doce", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"cassava_chips",
				"grocery",
				"shelf",
				"🥔",
				24,
				6,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"sugar_cookies",
				"grocery",
				"shelf",
				"🍪",
				24,
				4,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"butter_cookies",
				"grocery",
				"shelf",
				"🍪",
				12,
				14,
				{ { "tin", "lata", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"oat_cookies",
				"grocery",
				"shelf",
				"🍪",
				24,
				6,
				{ { "honey", "mel", 1 }, { "cocoa", "cacau", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"brigadeiro_jar",
				"grocery",
				"shelf",
				"🍫",
				12,
				12,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"cereal_candy",
				"grocery",
				"shelf",
				"🍬",
				24,
				3,
				{ { "bar", "barra", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"gummy_vitamins",
				"grocery",
				"shelf",
				"🍬",
				12,
				24,
				{ { "60un", "60 un", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"mints",
				"grocery",
				"shelf",
				"🍬",
				24,
				3,
				{ { "box", "caixinha", 1 }, { "sugarfree", "sem açúcar", 1.1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"chewing_gum_pack",
				"grocery",
				"shelf",
				"🍬",
				24,
				5,
				{ { "10un", "10 un", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"dark_chocolate70",
				"grocery",
				"shelf",
				"🍫",
				24,
				9,
				{ { "80g", "80 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"chocolate_eggs",
				"grocery",
				"shelf",
				"🥚",
				24,
				7,
				{ { "small", "pequeno", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"pistachio",
				"grocery",
				"shelf",
				"🥜",
				24,
				22,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"walnuts",
				"grocery",
				"shelf",
				"🥜",
				24,
				18,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"macadamia",
				"grocery",
				"shelf",
				"🥜",
				24,
				24,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"pumpkin_seeds",
				"grocery",
				"shelf",
				"🥜",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"goji_berry",
				"grocery",
				"shelf",
				"🍓",
				24,
				16,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"cranberry_dried",
				"grocery",
				"shelf",
				"🍓",
				24,
				12,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"pancake_mix",
				"grocery",
				"shelf",
				"🥞",
				12,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"brownie_mix",
				"grocery",
				"shelf",
				"🍫",
				12,
				11,
				{ { "450g", "450 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"pudding_mix",
				"grocery",
				"shelf",
				"🍮",
				24,
				4,
				{ { "vanilla", "baunilha", 1 }, { "chocolate", "chocolate", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"mousse_powder",
				"grocery",
				"shelf",
				"🍫",
				24,
				5,
				{ { "chocolate", "chocolate", 1 }, { "passion", "maracujá", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"whole_milk_powder",
				"grocery",
				"shelf",
				"🥛",
				12,
				18,
				{ { "400g", "400 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"coconut_sugar",
				"grocery",
				"shelf",
				"🥥",
				12,
				14,
				{ { "250g", "250 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"demerara",
				"grocery",
				"shelf",
				"🧂",
				10,
				8,
				{ { "1kg", "1 kg", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"pink_salt",
				"grocery",
				"shelf",
				"🧂",
				24,
				8,
				{ { "500g", "500 g", 1 }, { "grinder", "moedor", 1.6 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"bbq_rub",
				"grocery",
				"shelf",
				"🔥",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"onion_flakes",
				"grocery",
				"shelf",
				"🧂",
				24,
				6,
				{ { "50g", "50 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"nutmeg",
				"grocery",
				"shelf",
				"🧂",
				24,
				9,
				{ { "whole", "em grão", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"cloves",
				"grocery",
				"shelf",
				"🧂",
				24,
				6,
				{ { "20g", "20 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"star_anise",
				"grocery",
				"shelf",
				"🧂",
				24,
				8,
				{ { "20g", "20 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"mustard_seeds",
				"grocery",
				"shelf",
				"🧂",
				24,
				6,
				{ { "50g", "50 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"rosemary_dried",
				"grocery",
				"shelf",
				"🌿",
				24,
				5,
				{ { "10g", "10 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"basil_dried",
				"grocery",
				"shelf",
				"🌿",
				24,
				5,
				{ { "10g", "10 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_lentils",
				"grocery",
				"shelf",
				"🥫",
				24,
				7,
				{ { "400g", "400 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"canned_mushrooms",
				"grocery",
				"shelf",
				"🍄",
				24,
				9,
				{ { "sliced", "fatiado", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"canned_beets",
				"grocery",
				"shelf",
				"🥫",
				24,
				6,
				{ { "cubes", "em cubos", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"sweet_corn_cream",
				"grocery",
				"shelf",
				"🌽",
				24,
				5,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"chicken_pate",
				"grocery",
				"shelf",
				"🥫",
				24,
				4,
				{ { "100g", "100 g", 1 }, { "ham", "presunto", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"jam_strawberry",
				"grocery",
				"shelf",
				"🍓",
				12,
				11,
				{ { "320g", "320 g", 1 }, { "diet", "diet", 1.2 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"jam_orange",
				"grocery",
				"shelf",
				"🍯",
				12,
				11,
				{ { "320g", "320 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"pepper_jelly",
				"grocery",
				"shelf",
				"🔥",
				12,
				13,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"still_water_kids",
				"drinks",
				"shelf",
				"💧",
				24,
				2,
				{ { "300ml", "300 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"coconut_water_box",
				"drinks",
				"shelf",
				"🥥",
				12,
				5,
				{ { "1l", "1 l", 1 }, { "330ml", "330 ml", 0.45 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"pineapple_mint_juice",
				"drinks",
				"fridge",
				"🍍",
				12,
				10,
				{ { "1l", "1 l", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"cajuina",
				"drinks",
				"shelf",
				"🥤",
				12,
				8,
				{ { "500ml", "500 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"ginger_shot",
				"drinks",
				"fridge",
				"🥤",
				24,
				6,
				{ { "60ml", "60 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"chocolate_shake",
				"drinks",
				"fridge",
				"🍫",
				12,
				8,
				{ { "300ml", "300 ml", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"sports_water",
				"drinks",
				"fridge",
				"💧",
				12,
				4,
				{ { "500ml", "500 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"cherry_soda",
				"drinks",
				"fridge",
				"🥤",
				12,
				6,
				{ { "350ml", "lata", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"tubaina",
				"drinks",
				"fridge",
				"🥤",
				12,
				4,
				{ { "2l", "2 l", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"apple_cider_nonalc",
				"drinks",
				"shelf",
				"🍎",
				12,
				14,
				{ { "660ml", "660 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"labneh",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "250g", "250 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"curd_milk",
				"dairy",
				"fridge",
				"🥛",
				12,
				6,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"prato_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				12,
				{ { "sliced", "fatiado", 1 }, { "block", "peça", 1.4 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"emmental",
				"dairy",
				"fridge",
				"🧀",
				12,
				22,
				{ { "sliced", "fatiado", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"burrata",
				"dairy",
				"fridge",
				"🧀",
				12,
				26,
				{ { "150g", "150 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"grated_parmesan",
				"dairy",
				"shelf",
				"🧀",
				24,
				8,
				{ { "50g", "50 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"vegan_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				18,
				{ { "150g", "150 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"oat_yogurt",
				"dairy",
				"fridge",
				"🥛",
				12,
				8,
				{ { "plain", "natural", 1 }, { "mango", "manga", 1.05 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"frozen_pao_de_mel",
				"frozen",
				"freezer",
				"🍯",
				12,
				9,
				{ { "6un", "6 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_empanadas",
				"frozen",
				"freezer",
				"🥟",
				12,
				18,
				{ { "beef", "carne", 1 }, { "cheese", "queijo", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_dumplings",
				"frozen",
				"freezer",
				"🥟",
				12,
				20,
				{ { "pork", "porco", 1 }, { "veg", "legumes", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_pierogi",
				"frozen",
				"freezer",
				"🥟",
				12,
				16,
				{ { "potato", "batata", 1 } },
				{ B.nortense, B.quintal }
			),
			fam(
				"frozen_meatballs",
				"frozen",
				"freezer",
				"🍖",
				12,
				18,
				{ { "beef", "carne", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_salmon",
				"frozen",
				"freezer",
				"🐟",
				12,
				38,
				{ { "fillet", "filé", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_tilapia",
				"frozen",
				"freezer",
				"🐟",
				12,
				24,
				{ { "fillet", "filé", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_squid",
				"frozen",
				"freezer",
				"🦐",
				12,
				28,
				{ { "rings", "anéis", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam("fruit_pop", "frozen", "freezer", "🍨", 24, 4, {
				{ "lemon", "limão", 1 },
				{ "strawberry", "morango", 1 },
				{ "coconut", "coco", 1 },
			}, { B.brisamar, B.nortense, B.quintal }),
			fam(
				"gelato",
				"frozen",
				"freezer",
				"🍨",
				12,
				28,
				{ { "pistachio", "pistache", 1 }, { "chocolate", "chocolate", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"mopping_bucket",
				"household",
				"shelf",
				"🧽",
				6,
				48,
				{ { "spin", "centrífugo", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"lint_roller",
				"household",
				"shelf",
				"🧽",
				12,
				12,
				{ { "refill", "refil", 0.7 }, { "full", "completo", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"drain_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				12,
				{ { "gel", "gel", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"plunger",
				"household",
				"shelf",
				"🧽",
				12,
				16,
				{ { "standard", "padrão", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"ironing_water",
				"household",
				"shelf",
				"💧",
				12,
				7,
				{ { "1l", "1 l", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"shoe_polish",
				"household",
				"shelf",
				"🧴",
				24,
				8,
				{ { "black", "preto", 1 }, { "brown", "marrom", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"glass_wipes",
				"household",
				"shelf",
				"🧻",
				24,
				8,
				{ { "20un", "20 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"napkin_holder",
				"household",
				"shelf",
				"🧻",
				12,
				14,
				{ { "wood", "madeira", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"ice_tray",
				"household",
				"shelf",
				"🧊",
				24,
				6,
				{ { "silicone", "silicone", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"kitchen_towel",
				"household",
				"shelf",
				"🧻",
				24,
				9,
				{ { "2un", "2 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"cotton_rounds_xl",
				"personal",
				"shelf",
				"⚪",
				24,
				6,
				{ { "80un", "80 un", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"deodorant_roll",
				"personal",
				"shelf",
				"🧴",
				24,
				9,
				{ { "unscented", "sem perfume", 1 }, { "sport", "esporte", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"whitening_paste",
				"personal",
				"shelf",
				"🦷",
				24,
				9,
				{ { "90g", "90 g", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"kids_toothpaste",
				"personal",
				"shelf",
				"🦷",
				24,
				6,
				{ { "50g", "50 g", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"tongue_cleaner",
				"personal",
				"shelf",
				"🦷",
				24,
				5,
				{ { "1un", "1 un", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"hair_spray",
				"personal",
				"shelf",
				"💇",
				12,
				16,
				{ { "250ml", "250 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"bb_cream",
				"personal",
				"shelf",
				"💄",
				12,
				28,
				{ { "light", "claro", 1 }, { "medium", "médio", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"lipstick",
				"personal",
				"shelf",
				"💄",
				12,
				22,
				{ { "red", "vermelho", 1 }, { "nude", "nude", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"makeup_sponge",
				"personal",
				"shelf",
				"💄",
				24,
				9,
				{ { "1un", "1 un", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"tweezers",
				"personal",
				"shelf",
				"💅",
				24,
				8,
				{ { "slant", "chanfrada", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"dog_harness",
				"pet",
				"shelf",
				"🦮",
				6,
				45,
				{ { "small", "P", 1 }, { "medium", "M", 1.2 } },
				{ B.petuxa }
			),
			fam(
				"cat_carrier",
				"pet",
				"shelf",
				"🐱",
				4,
				95,
				{ { "small", "pequena", 1 } },
				{ B.petuxa }
			),
			fam(
				"fish_net",
				"pet",
				"shelf",
				"🐠",
				24,
				7,
				{ { "small", "pequena", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"bird_toy",
				"pet",
				"shelf",
				"🐦",
				24,
				9,
				{ { "swing", "balanço", 1 }, { "bell", "sininho", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"dog_dental_stick",
				"pet",
				"shelf",
				"🦴",
				24,
				9,
				{ { "7un", "7 un", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"cat_grass",
				"pet",
				"shelf",
				"🌿",
				24,
				8,
				{ { "kit", "kit", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"hamster_wheel",
				"pet",
				"shelf",
				"🐹",
				12,
				28,
				{ { "standard", "padrão", 1 } },
				{ B.petuxa }
			),
			fam(
				"glitter_glue",
				"stationery",
				"shelf",
				"🎨",
				24,
				6,
				{ { "6c", "6 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"eva_sheets",
				"stationery",
				"shelf",
				"🎨",
				24,
				3,
				{ { "sheet", "folha", 1 }, { "glitter", "com glitter", 1.4 } },
				{ B.escriba, B.traco }
			),
			fam(
				"graph_paper",
				"stationery",
				"shelf",
				"📝",
				24,
				8,
				{ { "pad", "bloco", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"index_cards",
				"stationery",
				"shelf",
				"📝",
				24,
				6,
				{ { "100un", "100 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"fountain_pen",
				"stationery",
				"shelf",
				"📝",
				12,
				38,
				{ { "blue", "azul", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"paper_punch",
				"stationery",
				"shelf",
				"📎",
				12,
				22,
				{ { "2holes", "2 furos", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"binder_clips",
				"stationery",
				"shelf",
				"📎",
				24,
				6,
				{ { "12un", "12 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"water_balloons",
				"toys",
				"shelf",
				"🎈",
				24,
				5,
				{ { "50un", "50 un", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_blocks_wood",
				"toys",
				"shelf",
				"🧱",
				6,
				42,
				{ { "50pc", "50 peças", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"doll_house",
				"toys",
				"shelf",
				"🧸",
				4,
				120,
				{ { "small", "pequena", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"rc_car",
				"toys",
				"shelf",
				"🚗",
				6,
				110,
				{ { "buggy", "buggy", 1 }, { "truck", "caminhonete", 1.1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"chess_set",
				"toys",
				"shelf",
				"🎲",
				12,
				32,
				{ { "wood", "madeira", 1 }, { "magnetic", "magnético", 0.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"marbles",
				"toys",
				"shelf",
				"⚪",
				24,
				5,
				{ { "30un", "30 un", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"stickers_book",
				"toys",
				"shelf",
				"📒",
				24,
				9,
				{ { "animals", "animais", 1 }, { "space", "espaço", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"throat_spray",
				"pharmacy",
				"shelf",
				"💧",
				12,
				18,
				{ { "mint", "menta", 1 }, { "honey", "mel", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"eye_mask_gel",
				"pharmacy",
				"shelf",
				"💤",
				12,
				16,
				{ { "1un", "1 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"compression_socks",
				"pharmacy",
				"shelf",
				"🩺",
				12,
				45,
				{ { "m", "M", 1 }, { "g", "G", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"wrist_brace",
				"pharmacy",
				"shelf",
				"🩹",
				12,
				38,
				{ { "standard", "padrão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"glucose_meter",
				"pharmacy",
				"shelf",
				"🩺",
				6,
				85,
				{ { "kit", "kit", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"nicotine_gum",
				"pharmacy",
				"shelf",
				"💊",
				12,
				42,
				{ { "2mg", "2 mg", 1 }, { "4mg", "4 mg", 1.15 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"melatonin",
				"pharmacy",
				"shelf",
				"💤",
				12,
				32,
				{ { "60tab", "60 comp.", 1 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Lote L10: padaria, regionais, conservas e molhos, chás e cafés, frios, congelados, casa e cozinha, jardim, carro, beleza, bebê, pet, papelaria, brinquedos e farmácia.
		id = "L10",
		families = {
			fam(
				"croissant_pack",
				"grocery",
				"shelf",
				"🥐",
				12,
				11,
				{ { "4un", "4 un", 1 }, { "butter", "manteiga", 1.2 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"sweet_bread",
				"grocery",
				"shelf",
				"🍞",
				12,
				8,
				{ { "400g", "400 g", 1 }, { "coconut", "coco", 1.1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"brioche_loaf",
				"grocery",
				"shelf",
				"🍞",
				12,
				12,
				{ { "450g", "450 g", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"rye_bread",
				"grocery",
				"shelf",
				"🍞",
				12,
				10,
				{ { "500g", "500 g", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"sourdough",
				"grocery",
				"shelf",
				"🍞",
				12,
				16,
				{ { "600g", "600 g", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"bagels",
				"grocery",
				"shelf",
				"🥯",
				12,
				12,
				{ { "4un", "4 un", 1 }, { "sesame", "gergelim", 1.05 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"pita_bread",
				"grocery",
				"shelf",
				"🥙",
				12,
				8,
				{ { "6un", "6 un", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"english_muffin",
				"grocery",
				"shelf",
				"🍞",
				12,
				10,
				{ { "6un", "6 un", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"cornbread_cake",
				"grocery",
				"shelf",
				"🍰",
				12,
				9,
				{ { "350g", "350 g", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"carrot_cake",
				"grocery",
				"shelf",
				"🍰",
				12,
				11,
				{ { "chocolate", "cobertura de chocolate", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"rolled_cake",
				"grocery",
				"shelf",
				"🍰",
				12,
				13,
				{ { "guava", "goiabada", 1 }, { "dulce", "doce de leite", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"muffins_pack",
				"grocery",
				"shelf",
				"🧁",
				12,
				10,
				{ { "blueberry", "mirtilo", 1 }, { "chocolate", "chocolate", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"cupcakes",
				"grocery",
				"shelf",
				"🧁",
				12,
				9,
				{ { "vanilla", "baunilha", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"donuts_pack",
				"grocery",
				"shelf",
				"🍩",
				12,
				10,
				{ { "4un", "4 un", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"churros_pack",
				"grocery",
				"shelf",
				"🍩",
				12,
				9,
				{ { "dulce", "doce de leite", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"biscotti",
				"grocery",
				"shelf",
				"🍪",
				24,
				9,
				{ { "almond", "amêndoa", 1 } },
				{ B.fornalha, B.celia }
			),
			fam(
				"polvilho_biscuit",
				"grocery",
				"shelf",
				"🥨",
				24,
				5,
				{ { "100g", "100 g", 1 }, { "cheese", "queijo", 1.15 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"rice_cookies",
				"grocery",
				"shelf",
				"🍪",
				24,
				6,
				{ { "cocoa", "cacau", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"wholegrain_toast",
				"grocery",
				"shelf",
				"🍞",
				24,
				6,
				{ { "160g", "160 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"crispbread",
				"grocery",
				"shelf",
				"🍘",
				24,
				9,
				{ { "250g", "250 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"tucupi",
				"grocery",
				"shelf",
				"🍲",
				12,
				14,
				{ { "1l", "1 L", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"jambu_dried",
				"grocery",
				"shelf",
				"🌿",
				24,
				9,
				{ { "30g", "30 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"dende_oil",
				"grocery",
				"shelf",
				"🛢",
				12,
				12,
				{ { "200ml", "200 ml", 1 }, { "500ml", "500 ml", 2.2 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"dried_shrimp",
				"grocery",
				"shelf",
				"🦐",
				24,
				16,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"sun_dried_beef",
				"grocery",
				"shelf",
				"🥩",
				12,
				32,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"jerked_beef",
				"grocery",
				"shelf",
				"🥩",
				12,
				28,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"baru_nuts",
				"grocery",
				"shelf",
				"🥜",
				24,
				19,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"cupuacu_pulp",
				"frozen",
				"freezer",
				"🍧",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"pequi_jar",
				"grocery",
				"shelf",
				"🥫",
				12,
				16,
				{ { "300g", "300 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"rapadura",
				"grocery",
				"shelf",
				"🍬",
				24,
				5,
				{ { "tablet", "tablete", 1 }, { "ginger", "gengibre", 1.1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"cocada_bar",
				"grocery",
				"shelf",
				"🥥",
				24,
				3,
				{ { "white", "branca", 1 }, { "burnt", "queimada", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"pe_de_moleque",
				"grocery",
				"shelf",
				"🥜",
				24,
				3,
				{ { "bar", "barra", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"quince_paste",
				"grocery",
				"shelf",
				"🍮",
				12,
				10,
				{ { "300g", "300 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"banana_paste",
				"grocery",
				"shelf",
				"🍌",
				24,
				4,
				{ { "bar", "tablete", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"fig_jam",
				"grocery",
				"shelf",
				"🍯",
				12,
				14,
				{ { "250g", "250 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"pumpkin_sweet",
				"grocery",
				"shelf",
				"🎃",
				12,
				9,
				{ { "coconut", "com coco", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"tapioca_granulated",
				"grocery",
				"shelf",
				"🥣",
				24,
				6,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"rice_flakes",
				"grocery",
				"shelf",
				"🍚",
				24,
				5,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"cassava_gum",
				"grocery",
				"shelf",
				"🥣",
				24,
				7,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"tropeiro_kit",
				"grocery",
				"shelf",
				"🥘",
				12,
				14,
				{ { "400g", "400 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"vatapa_mix",
				"grocery",
				"shelf",
				"🥘",
				12,
				11,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"acaraje_mix",
				"grocery",
				"shelf",
				"🥘",
				12,
				12,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"pacoca_jar",
				"grocery",
				"shelf",
				"🥜",
				12,
				15,
				{ { "50un", "pote 50 un", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_corned_beef",
				"grocery",
				"shelf",
				"🥫",
				24,
				13,
				{ { "320g", "320 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"canned_quail_eggs",
				"grocery",
				"shelf",
				"🥚",
				12,
				10,
				{ { "300g", "300 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"canned_artichoke",
				"grocery",
				"shelf",
				"🥫",
				12,
				18,
				{ { "280g", "280 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"sun_dried_tomato",
				"grocery",
				"shelf",
				"🍅",
				12,
				16,
				{ { "180g", "180 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"roasted_peppers",
				"grocery",
				"shelf",
				"🌶",
				12,
				14,
				{ { "280g", "280 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"caponata",
				"grocery",
				"shelf",
				"🍆",
				12,
				15,
				{ { "280g", "280 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"garlic_sauce",
				"grocery",
				"shelf",
				"🧄",
				12,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"sweet_chili",
				"grocery",
				"shelf",
				"🌶",
				12,
				10,
				{ { "300ml", "300 ml", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"oyster_sauce",
				"grocery",
				"shelf",
				"🦪",
				12,
				12,
				{ { "250ml", "250 ml", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"hoisin",
				"grocery",
				"shelf",
				"🍲",
				12,
				13,
				{ { "250ml", "250 ml", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"tartar_sauce",
				"grocery",
				"shelf",
				"🥫",
				12,
				8,
				{ { "200g", "200 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"caesar_dressing",
				"grocery",
				"shelf",
				"🥗",
				12,
				11,
				{ { "235ml", "235 ml", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"honey_mustard",
				"grocery",
				"shelf",
				"🍯",
				12,
				10,
				{ { "200g", "200 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"salad_dressing",
				"grocery",
				"shelf",
				"🥗",
				12,
				9,
				{ { "lemon", "limão", 1 }, { "herbs", "ervas", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"guacamole_jar",
				"grocery",
				"fridge",
				"🥑",
				12,
				14,
				{ { "200g", "200 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"tzatziki",
				"dairy",
				"fridge",
				"🥒",
				12,
				12,
				{ { "200g", "200 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"cranberry_juice",
				"drinks",
				"fridge",
				"🧃",
				12,
				9,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"tomato_juice",
				"drinks",
				"shelf",
				"🍅",
				12,
				7,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"green_juice",
				"drinks",
				"fridge",
				"🥬",
				12,
				10,
				{ { "300ml", "300 ml", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"beet_juice",
				"drinks",
				"fridge",
				"🥤",
				12,
				9,
				{ { "300ml", "300 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"sugarcane_juice",
				"drinks",
				"fridge",
				"🥤",
				12,
				6,
				{ { "500ml", "500 ml", 1 }, { "lemon", "com limão", 1.05 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"iced_mate",
				"drinks",
				"fridge",
				"🧉",
				12,
				5,
				{ { "lemon", "limão", 1 }, { "peach", "pêssego", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"chimarrao_herb",
				"grocery",
				"shelf",
				"🧉",
				12,
				14,
				{ { "1kg", "1 kg", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"terere_herb",
				"grocery",
				"shelf",
				"🧉",
				12,
				12,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"chamomile_tea",
				"grocery",
				"shelf",
				"🍵",
				24,
				5,
				{ { "10sach", "10 sachês", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"fennel_tea",
				"grocery",
				"shelf",
				"🍵",
				24,
				5,
				{ { "10sach", "10 sachês", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"ginger_tea",
				"grocery",
				"shelf",
				"🍵",
				24,
				6,
				{ { "lemon", "com limão", 1 } },
				{ B.nortense, B.lumare, B.bravana }
			),
			fam(
				"rooibos",
				"grocery",
				"shelf",
				"🍵",
				24,
				9,
				{ { "20sach", "20 sachês", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"chai_mix",
				"grocery",
				"shelf",
				"☕",
				12,
				14,
				{ { "200g", "200 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"decaf_coffee",
				"grocery",
				"shelf",
				"☕",
				12,
				18,
				{ { "250g", "250 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"espresso_ground",
				"grocery",
				"shelf",
				"☕",
				12,
				22,
				{ { "250g", "250 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"drip_coffee",
				"grocery",
				"shelf",
				"☕",
				12,
				16,
				{ { "10un", "10 sachês", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"malted_milk",
				"grocery",
				"shelf",
				"🥛",
				12,
				15,
				{ { "400g", "400 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"barley_drink",
				"grocery",
				"shelf",
				"☕",
				12,
				12,
				{ { "200g", "200 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"soda_water_lemon",
				"drinks",
				"fridge",
				"🍋",
				24,
				3,
				{ { "350ml", "350 ml", 1 } },
				{ B.brisamar, B.lumare, B.bravana, B.nortense }
			),
			fam(
				"tamarind_soda",
				"drinks",
				"fridge",
				"🥤",
				24,
				4,
				{ { "350ml", "350 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"cream_soda",
				"drinks",
				"fridge",
				"🥤",
				24,
				4,
				{ { "350ml", "350 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"electrolyte_drink",
				"drinks",
				"fridge",
				"🥤",
				24,
				6,
				{ { "500ml", "500 ml", 1 } },
				{ B.bravana, B.nortense }
			),
			fam(
				"quark",
				"dairy",
				"fridge",
				"🥛",
				12,
				8,
				{ { "250g", "250 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"butter_unsalted",
				"dairy",
				"fridge",
				"🧈",
				24,
				10,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"requeijao_cup",
				"dairy",
				"fridge",
				"🧀",
				12,
				8,
				{ { "200g", "200 g", 1 }, { "light", "light", 1 } },
				{ B.celia, B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"catupiry_style",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "400g", "400 g", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"smoked_provolone",
				"dairy",
				"fridge",
				"🧀",
				12,
				18,
				{ { "200g", "200 g", 1 } },
				{ B.quintal, B.ocaviva }
			),
			fam(
				"canastra_cheese",
				"dairy",
				"fridge",
				"🧀",
				12,
				34,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"serrano_ham",
				"dairy",
				"fridge",
				"🥓",
				12,
				26,
				{ { "100g", "100 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"chicken_sausage",
				"dairy",
				"fridge",
				"🌭",
				12,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"liver_pate",
				"dairy",
				"fridge",
				"🥫",
				24,
				6,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"tofu",
				"dairy",
				"fridge",
				"🍱",
				12,
				9,
				{ { "firm", "firme", 1 }, { "silken", "macio", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"plant_burger",
				"frozen",
				"freezer",
				"🍔",
				12,
				16,
				{ { "2un", "2 un", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"filled_chbread",
				"frozen",
				"freezer",
				"🧀",
				12,
				14,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_pastel",
				"frozen",
				"freezer",
				"🥟",
				12,
				12,
				{ { "cheese", "queijo", 1 }, { "meat", "carne", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_esfiha",
				"frozen",
				"freezer",
				"🥟",
				12,
				13,
				{ { "meat", "carne", 1 }, { "cheese", "queijo", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_chicken_pie",
				"frozen",
				"freezer",
				"🥧",
				12,
				15,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_acai_cup",
				"frozen",
				"freezer",
				"🍧",
				24,
				7,
				{ { "200ml", "200 ml", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_cassava",
				"frozen",
				"freezer",
				"🥔",
				12,
				9,
				{ { "1kg", "1 kg", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_okra",
				"frozen",
				"freezer",
				"🥬",
				12,
				8,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_cod",
				"frozen",
				"freezer",
				"🐟",
				12,
				38,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"ice_cream_cake",
				"frozen",
				"freezer",
				"🍰",
				12,
				26,
				{ { "1l", "1 L", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"cheesecake",
				"frozen",
				"freezer",
				"🍰",
				12,
				24,
				{ { "strawberry", "morango", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"laundry_pods",
				"household",
				"shelf",
				"🧺",
				12,
				26,
				{ { "20un", "20 cápsulas", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"color_safe_bleach",
				"household",
				"shelf",
				"🧴",
				12,
				9,
				{ { "1l", "1 L", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"starch_spray",
				"household",
				"shelf",
				"🧴",
				12,
				9,
				{ { "300ml", "300 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"descaler",
				"household",
				"shelf",
				"🧴",
				12,
				11,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"grill_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				12,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"stainless_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				14,
				{ { "400ml", "400 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"wood_floor_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				11,
				{ { "1l", "1 L", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"mold_remover",
				"household",
				"shelf",
				"🧴",
				12,
				13,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"microfiber_cloth",
				"household",
				"shelf",
				"🧽",
				24,
				7,
				{ { "3un", "3 un", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"toilet_brush",
				"household",
				"shelf",
				"🧹",
				12,
				12,
				{ { "holder", "com suporte", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"dustpan",
				"household",
				"shelf",
				"🧹",
				12,
				9,
				{ { "long", "cabo longo", 1.3 }, { "small", "pequena", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"squeegee",
				"household",
				"shelf",
				"🧹",
				12,
				14,
				{ { "40cm", "40 cm", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"clothesline",
				"household",
				"shelf",
				"🧺",
				12,
				10,
				{ { "10m", "10 m", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"ironing_cover",
				"household",
				"shelf",
				"🧺",
				12,
				16,
				{ { "standard", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"lunch_box",
				"household",
				"shelf",
				"🍱",
				12,
				22,
				{ { "thermal", "térmica", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"reusable_bottle",
				"household",
				"shelf",
				"💧",
				12,
				24,
				{ { "500ml", "500 ml", 1 }, { "1l", "1 L", 1.3 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"thermos",
				"household",
				"shelf",
				"☕",
				12,
				38,
				{ { "1l", "1 L", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"kitchen_timer",
				"household",
				"shelf",
				"⏲",
				12,
				16,
				{ { "digital", "digital", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"can_opener",
				"household",
				"shelf",
				"🥫",
				12,
				12,
				{ { "manual", "manual", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"peeler",
				"household",
				"shelf",
				"🥕",
				12,
				9,
				{ { "steel", "inox", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"grater",
				"household",
				"shelf",
				"🧀",
				12,
				14,
				{ { "4side", "4 faces", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"cutting_board",
				"household",
				"shelf",
				"🔪",
				12,
				22,
				{ { "bamboo", "bambu", 1 }, { "plastic", "plástico", 0.7 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"measuring_cups",
				"household",
				"shelf",
				"🥄",
				12,
				14,
				{ { "set", "jogo", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"silicone_spatula",
				"household",
				"shelf",
				"🥄",
				12,
				11,
				{ { "medium", "média", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"baking_tray",
				"household",
				"shelf",
				"🍪",
				12,
				24,
				{ { "medium", "média", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"muffin_cups",
				"household",
				"shelf",
				"🧁",
				24,
				5,
				{ { "50un", "50 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"party_balloons",
				"household",
				"shelf",
				"🎈",
				24,
				6,
				{ { "25un", "25 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"birthday_candles",
				"household",
				"shelf",
				"🕯",
				24,
				4,
				{ { "numbers", "números", 1 }, { "sparkler", "faísca", 1.3 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"gift_bag",
				"household",
				"shelf",
				"🎁",
				24,
				5,
				{ { "medium", "média", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"gift_wrap",
				"household",
				"shelf",
				"🎁",
				24,
				4,
				{ { "roll", "rolo", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"doorstop",
				"household",
				"shelf",
				"🚪",
				12,
				9,
				{ { "rubber", "borracha", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"power_strip",
				"household",
				"shelf",
				"🔌",
				12,
				22,
				{ { "4out", "4 tomadas", 1 }, { "usb", "com USB", 1.4 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"usb_cable",
				"household",
				"shelf",
				"🔌",
				24,
				14,
				{ { "1m", "1 m", 1 }, { "2m", "2 m", 1.3 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"phone_charger",
				"household",
				"shelf",
				"🔋",
				12,
				34,
				{ { "20w", "20 W", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"earphones",
				"household",
				"shelf",
				"🎧",
				12,
				29,
				{ { "wired", "com fio", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"garden_soil",
				"household",
				"shelf",
				"🌱",
				12,
				9,
				{ { "5kg", "5 kg", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"plant_fertilizer",
				"household",
				"shelf",
				"🌱",
				12,
				12,
				{ { "250ml", "250 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"flower_seeds",
				"household",
				"shelf",
				"🌻",
				24,
				4,
				{ { "sunflower", "girassol", 1 }, { "daisy", "margarida", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"herb_seeds",
				"household",
				"shelf",
				"🌿",
				24,
				4,
				{ { "basil", "manjericão", 1 }, { "parsley", "salsinha", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"plant_pot",
				"household",
				"shelf",
				"🌱",
				12,
				12,
				{ { "small", "pequeno", 1 }, { "medium", "médio", 1.8 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"watering_can",
				"household",
				"shelf",
				"💧",
				12,
				16,
				{ { "2l", "2 L", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"car_shampoo",
				"household",
				"shelf",
				"🚗",
				12,
				14,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"car_wax",
				"household",
				"shelf",
				"🚗",
				12,
				22,
				{ { "200g", "200 g", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"tire_shine",
				"household",
				"shelf",
				"🚗",
				12,
				13,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"windshield_fluid",
				"household",
				"shelf",
				"🚗",
				12,
				8,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"car_air_freshener",
				"household",
				"shelf",
				"🚗",
				24,
				7,
				{ { "vanilla", "baunilha", 1 }, { "new_car", "carro novo", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"sheet_mask",
				"personal",
				"shelf",
				"🧖",
				24,
				9,
				{ { "aloe", "babosa", 1 }, { "coal", "carvão", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"face_serum",
				"personal",
				"shelf",
				"💧",
				12,
				39,
				{ { "vitc", "vitamina C", 1 }, { "ha", "ácido hialurônico", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"eye_cream",
				"personal",
				"shelf",
				"👁",
				12,
				36,
				{ { "15g", "15 g", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"toner",
				"personal",
				"shelf",
				"💧",
				12,
				24,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"exfoliant_face",
				"personal",
				"shelf",
				"🧴",
				12,
				19,
				{ { "100g", "100 g", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"curl_cream",
				"personal",
				"shelf",
				"💇",
				12,
				18,
				{ { "300ml", "300 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_tonic",
				"personal",
				"shelf",
				"💇",
				12,
				26,
				{ { "100ml", "100 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"beard_oil",
				"personal",
				"shelf",
				"🧔",
				12,
				29,
				{ { "30ml", "30 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"sanitizing_wipes",
				"personal",
				"shelf",
				"🧻",
				24,
				6,
				{ { "20un", "20 un", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"nail_clipper",
				"personal",
				"shelf",
				"💅",
				24,
				8,
				{ { "std", "padrão", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"cuticle_oil",
				"personal",
				"shelf",
				"💅",
				24,
				9,
				{ { "10ml", "10 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"bath_bombs",
				"personal",
				"shelf",
				"🛁",
				24,
				9,
				{ { "lavender", "lavanda", 1 }, { "rose", "rosas", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"loofah",
				"personal",
				"shelf",
				"🧽",
				24,
				6,
				{ { "natural", "natural", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"shower_cap",
				"personal",
				"shelf",
				"🚿",
				24,
				4,
				{ { "std", "padrão", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"pocket_mirror",
				"personal",
				"shelf",
				"💄",
				24,
				8,
				{ { "round", "redonda", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"eyeliner",
				"personal",
				"shelf",
				"💄",
				24,
				16,
				{ { "black", "preto", 1 }, { "brown", "marrom", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"blush",
				"personal",
				"shelf",
				"💄",
				12,
				22,
				{ { "pink", "rosado", 1 }, { "peach", "pêssego", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"face_powder",
				"personal",
				"shelf",
				"💄",
				12,
				24,
				{ { "light", "claro", 1 }, { "medium", "médio", 1 }, { "dark", "escuro", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"concealer",
				"personal",
				"shelf",
				"💄",
				12,
				21,
				{ { "light", "claro", 1 }, { "medium", "médio", 1 }, { "dark", "escuro", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"baby_lotion",
				"personal",
				"shelf",
				"👶",
				12,
				16,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"diaper_cream",
				"pharmacy",
				"shelf",
				"👶",
				12,
				18,
				{ { "45g", "45 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"baby_bottle",
				"personal",
				"shelf",
				"🍼",
				12,
				26,
				{ { "150ml", "150 ml", 1 }, { "260ml", "260 ml", 1.15 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"pacifier",
				"personal",
				"shelf",
				"👶",
				12,
				19,
				{ { "0_6m", "0-6 meses", 1 }, { "6m", "6+ meses", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"baby_food_jar",
				"grocery",
				"shelf",
				"👶",
				24,
				7,
				{ { "apple", "maçã", 1 }, { "veg", "legumes com carne", 1.2 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"baby_cereal",
				"grocery",
				"shelf",
				"👶",
				12,
				14,
				{ { "rice", "arroz", 1 }, { "oats", "aveia", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"teether",
				"toys",
				"shelf",
				"👶",
				12,
				14,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"cat_wet_pouch",
				"pet",
				"shelf",
				"🐱",
				24,
				4,
				{ { "chicken", "frango", 1 }, { "fish", "peixe", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"dog_biscuits",
				"pet",
				"shelf",
				"🐶",
				24,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_carpet",
				"pet",
				"shelf",
				"🐶",
				12,
				24,
				{ { "30un", "30 un", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"poop_bags",
				"pet",
				"shelf",
				"🐶",
				24,
				6,
				{ { "60un", "60 un", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_brush",
				"pet",
				"shelf",
				"🐶",
				12,
				16,
				{ { "std", "padrão", 1 } },
				{ B.petuxa }
			),
			fam(
				"bird_swing",
				"pet",
				"shelf",
				"🐦",
				24,
				7,
				{ { "std", "padrão", 1 } },
				{ B.petuxa }
			),
			fam(
				"turtle_food",
				"pet",
				"shelf",
				"🐢",
				24,
				8,
				{ { "50g", "50 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"guinea_pig_hay",
				"pet",
				"shelf",
				"🐹",
				12,
				12,
				{ { "500g", "500 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"spiral_notebook",
				"stationery",
				"shelf",
				"📓",
				24,
				12,
				{ { "96f", "96 folhas", 1 }, { "200f", "200 folhas", 1.6 } },
				{ B.escriba, B.traco }
			),
			fam(
				"drawing_pad",
				"stationery",
				"shelf",
				"🎨",
				12,
				14,
				{ { "a4", "A4", 1 }, { "a3", "A3", 1.7 } },
				{ B.escriba, B.traco }
			),
			fam(
				"mechanical_pencil",
				"stationery",
				"shelf",
				"✏",
				24,
				7,
				{ { "05", "0,5 mm", 1 }, { "07", "0,7 mm", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"pencil_leads",
				"stationery",
				"shelf",
				"✏",
				24,
				3,
				{ { "05", "0,5 mm", 1 }, { "07", "0,7 mm", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"fineliner_set",
				"stationery",
				"shelf",
				"🖊",
				12,
				19,
				{ { "10col", "10 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"brush_pen_set",
				"stationery",
				"shelf",
				"🖌",
				12,
				24,
				{ { "12col", "12 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"oil_pastels",
				"stationery",
				"shelf",
				"🖍",
				12,
				13,
				{ { "12col", "12 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"protractor",
				"stationery",
				"shelf",
				"📐",
				24,
				3,
				{ { "180", "180°", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"set_squares",
				"stationery",
				"shelf",
				"📐",
				24,
				6,
				{ { "pair", "par", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"clipboard",
				"stationery",
				"shelf",
				"📋",
				12,
				9,
				{ { "a4", "A4", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"expanding_file",
				"stationery",
				"shelf",
				"📁",
				12,
				18,
				{ { "12div", "12 divisões", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"plastic_sleeves",
				"stationery",
				"shelf",
				"📁",
				24,
				9,
				{ { "50un", "50 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"washi_tape",
				"stationery",
				"shelf",
				"🎀",
				24,
				5,
				{ { "set3", "3 rolos", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"planner",
				"stationery",
				"shelf",
				"📅",
				12,
				32,
				{ { "2027", "2027", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"craft_scissors",
				"stationery",
				"shelf",
				"✂",
				24,
				6,
				{ { "kids", "escolar", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"city_bricks",
				"toys",
				"shelf",
				"🧱",
				12,
				49,
				{ { "200pc", "200 peças", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_truck",
				"toys",
				"shelf",
				"🚚",
				12,
				29,
				{ { "dump", "caçamba", 1 }, { "fire", "bombeiros", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_plane",
				"toys",
				"shelf",
				"✈",
				12,
				24,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_boat",
				"toys",
				"shelf",
				"⛵",
				12,
				19,
				{ { "bath", "de banho", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"bath_toys",
				"toys",
				"shelf",
				"🦆",
				12,
				16,
				{ { "ducks", "patinhos", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"musical_toy",
				"toys",
				"shelf",
				"🎹",
				12,
				39,
				{ { "keyboard", "teclado", 1 }, { "xylophone", "xilofone", 0.7 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"magic_kit",
				"toys",
				"shelf",
				"🎩",
				12,
				34,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"science_kit",
				"toys",
				"shelf",
				"🔬",
				12,
				49,
				{ { "volcano", "vulcão", 1 }, { "crystals", "cristais", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"beading_kit",
				"toys",
				"shelf",
				"📿",
				12,
				22,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"puppet",
				"toys",
				"shelf",
				"🧸",
				12,
				24,
				{ { "animal", "bichinho", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_tea_set",
				"toys",
				"shelf",
				"☕",
				12,
				29,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"racing_track",
				"toys",
				"shelf",
				"🏎",
				12,
				69,
				{ { "loop", "com looping", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"dart_board",
				"toys",
				"shelf",
				"🎯",
				12,
				39,
				{ { "magnetic", "magnética", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"bingo_game",
				"toys",
				"shelf",
				"🎲",
				12,
				29,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"ping_pong_set",
				"toys",
				"shelf",
				"🏓",
				12,
				34,
				{ { "2rack", "2 raquetes", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"badminton_set",
				"toys",
				"shelf",
				"🏸",
				12,
				39,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"soccer_ball",
				"toys",
				"shelf",
				"⚽",
				12,
				39,
				{ { "size5", "tamanho 5", 1 }, { "size3", "tamanho 3", 0.8 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"volleyball",
				"toys",
				"shelf",
				"🏐",
				12,
				36,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"allergy_eye_drops",
				"pharmacy",
				"shelf",
				"👁",
				12,
				22,
				{ { "10ml", "10 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"artificial_tears",
				"pharmacy",
				"shelf",
				"👁",
				12,
				18,
				{ { "15ml", "15 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"burn_gel",
				"pharmacy",
				"shelf",
				"🩹",
				12,
				16,
				{ { "50g", "50 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"hemorrhoid_cream",
				"pharmacy",
				"shelf",
				"💊",
				12,
				24,
				{ { "30g", "30 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"antifungal_cream",
				"pharmacy",
				"shelf",
				"💊",
				12,
				19,
				{ { "20g", "20 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"lice_shampoo",
				"pharmacy",
				"shelf",
				"🧴",
				12,
				22,
				{ { "100ml", "100 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"lice_comb",
				"pharmacy",
				"shelf",
				"🧴",
				24,
				8,
				{ { "steel", "metal", 1 } },
				{ B.vitalis }
			),
			fam(
				"blister_pads",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				16,
				{ { "6un", "6 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"finger_splint",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				12,
				{ { "std", "padrão", 1 } },
				{ B.vitalis }
			),
			fam(
				"hot_water_bottle",
				"pharmacy",
				"shelf",
				"🌡",
				12,
				24,
				{ { "1l", "1 L", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"nasal_aspirator",
				"pharmacy",
				"shelf",
				"👶",
				12,
				19,
				{ { "std", "padrão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"oximeter",
				"pharmacy",
				"shelf",
				"💓",
				12,
				89,
				{ { "finger", "de dedo", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"vitamin_d",
				"pharmacy",
				"shelf",
				"💊",
				12,
				29,
				{ { "2000ui", "2.000 UI", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"b_complex",
				"pharmacy",
				"shelf",
				"💊",
				12,
				19,
				{ { "30cp", "30 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"calcium",
				"pharmacy",
				"shelf",
				"💊",
				12,
				24,
				{ { "60cp", "60 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"fiber_supplement",
				"pharmacy",
				"shelf",
				"💊",
				12,
				29,
				{ { "200g", "200 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"creatine",
				"pharmacy",
				"shelf",
				"💪",
				12,
				79,
				{ { "300g", "300 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"whey_protein",
				"pharmacy",
				"shelf",
				"💪",
				12,
				99,
				{ { "900g", "900 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
		},
	},
	{
		-- Lote L11: massas e grãos especiais, enlatados, molhos, doces, bebidas, laticínios, congelados, limpeza, utilidades, beleza, farmácia, pet, papelaria e brinquedos.
		id = "L11",
		families = {
			fam(
				"orzo",
				"grocery",
				"shelf",
				"🍝",
				24,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"rigatoni",
				"grocery",
				"shelf",
				"🍝",
				24,
				6,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense, B.lumare }
			),
			fam(
				"tagliatelle",
				"grocery",
				"shelf",
				"🍝",
				24,
				9,
				{ { "500g", "500 g", 1 }, { "spinach", "espinafre", 1.1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"cannelloni",
				"grocery",
				"shelf",
				"🍝",
				12,
				11,
				{ { "250g", "250 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"conchiglie",
				"grocery",
				"shelf",
				"🍝",
				24,
				6,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"ravioli_dry",
				"grocery",
				"shelf",
				"🍝",
				12,
				12,
				{ { "cheese", "queijo", 1 }, { "meat", "carne", 1.1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"whole_pasta",
				"grocery",
				"shelf",
				"🍝",
				24,
				7,
				{ { "penne", "penne", 1 }, { "spag", "espaguete", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"chickpea_pasta",
				"grocery",
				"shelf",
				"🍝",
				12,
				13,
				{ { "250g", "250 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"soup_pasta",
				"grocery",
				"shelf",
				"🍜",
				24,
				4,
				{ { "letters", "letrinhas", 1 }, { "stars", "estrelinhas", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"yakisoba_noodles",
				"grocery",
				"shelf",
				"🍜",
				24,
				7,
				{ { "500g", "500 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"udon",
				"grocery",
				"shelf",
				"🍜",
				24,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"bulgur",
				"grocery",
				"shelf",
				"🌾",
				24,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"barley_grain",
				"grocery",
				"shelf",
				"🌾",
				24,
				7,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"millet",
				"grocery",
				"shelf",
				"🌾",
				24,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"amaranth",
				"grocery",
				"shelf",
				"🌾",
				24,
				12,
				{ { "200g", "200 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"buckwheat",
				"grocery",
				"shelf",
				"🌾",
				24,
				14,
				{ { "500g", "500 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"red_lentils",
				"grocery",
				"shelf",
				"🥣",
				24,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"fava_beans",
				"grocery",
				"shelf",
				"🥣",
				24,
				10,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"mung_beans",
				"grocery",
				"shelf",
				"🥣",
				24,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"green_peas_dry",
				"grocery",
				"shelf",
				"🥣",
				24,
				6,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"bean_flakes",
				"grocery",
				"shelf",
				"🥣",
				24,
				7,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"rice_mix",
				"grocery",
				"shelf",
				"🍚",
				12,
				12,
				{ { "3grains", "3 grãos", 1 }, { "red", "arroz vermelho", 1.2 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"seasoned_rice",
				"grocery",
				"shelf",
				"🍚",
				24,
				6,
				{ { "greek", "à grega", 1 }, { "garlic", "alho", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"chickpea_curry",
				"grocery",
				"shelf",
				"🥫",
				24,
				9,
				{ { "400g", "400 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"canned_chili",
				"grocery",
				"shelf",
				"🥫",
				24,
				11,
				{ { "400g", "400 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"stroganoff_can",
				"grocery",
				"shelf",
				"🥫",
				24,
				13,
				{ { "chicken", "frango", 1 }, { "beef", "carne", 1.2 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_ravioli",
				"grocery",
				"shelf",
				"🥫",
				24,
				10,
				{ { "400g", "400 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"canned_carrots",
				"grocery",
				"shelf",
				"🥕",
				24,
				5,
				{ { "300g", "300 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_green_beans",
				"grocery",
				"shelf",
				"🥫",
				24,
				6,
				{ { "300g", "300 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_potatoes",
				"grocery",
				"shelf",
				"🥔",
				24,
				6,
				{ { "300g", "300 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"canned_cherries",
				"grocery",
				"shelf",
				"🍒",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"canned_pears",
				"grocery",
				"shelf",
				"🍐",
				12,
				12,
				{ { "400g", "400 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"fruit_cocktail",
				"grocery",
				"shelf",
				"🍑",
				12,
				11,
				{ { "400g", "400 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"coconut_in_syrup",
				"grocery",
				"shelf",
				"🥥",
				12,
				10,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio }
			),
			fam(
				"tuna_pate",
				"grocery",
				"shelf",
				"🐟",
				24,
				6,
				{ { "170g", "170 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"anchovies",
				"grocery",
				"shelf",
				"🐟",
				24,
				14,
				{ { "50g", "50 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"smoked_oysters",
				"grocery",
				"shelf",
				"🦪",
				12,
				18,
				{ { "85g", "85 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"chipotle_sauce",
				"grocery",
				"shelf",
				"🌶",
				12,
				12,
				{ { "250ml", "250 ml", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"sriracha",
				"grocery",
				"shelf",
				"🌶",
				12,
				13,
				{ { "250ml", "250 ml", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"ponzu",
				"grocery",
				"shelf",
				"🍋",
				12,
				15,
				{ { "250ml", "250 ml", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"tahini_sauce",
				"grocery",
				"shelf",
				"🥙",
				12,
				11,
				{ { "200ml", "200 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"barbecue_glaze",
				"grocery",
				"shelf",
				"🍖",
				12,
				12,
				{ { "honey", "mel", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"bolognese_sauce",
				"grocery",
				"shelf",
				"🍝",
				24,
				8,
				{ { "340g", "340 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"four_cheese_sauce",
				"grocery",
				"shelf",
				"🧀",
				24,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"curry_paste",
				"grocery",
				"shelf",
				"🍛",
				12,
				14,
				{ { "red", "vermelho", 1 }, { "green", "verde", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"mint_sauce",
				"grocery",
				"shelf",
				"🌿",
				12,
				10,
				{ { "200g", "200 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"lemon_pepper",
				"grocery",
				"shelf",
				"🍋",
				24,
				6,
				{ { "60g", "60 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"chimichurri_dry",
				"grocery",
				"shelf",
				"🌿",
				24,
				6,
				{ { "40g", "40 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"saffron",
				"grocery",
				"shelf",
				"🌼",
				24,
				24,
				{ { "1g", "1 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"vanilla_pod",
				"grocery",
				"shelf",
				"🌼",
				24,
				19,
				{ { "2un", "2 favas", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"ginger_powder",
				"grocery",
				"shelf",
				"🧂",
				24,
				6,
				{ { "30g", "30 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"cardamom",
				"grocery",
				"shelf",
				"🧂",
				24,
				12,
				{ { "20g", "20 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"fennel_seeds",
				"grocery",
				"shelf",
				"🧂",
				24,
				5,
				{ { "30g", "30 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"thyme_dried",
				"grocery",
				"shelf",
				"🌿",
				24,
				5,
				{ { "10g", "10 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"dill_dried",
				"grocery",
				"shelf",
				"🌿",
				24,
				5,
				{ { "10g", "10 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"chili_flakes",
				"grocery",
				"shelf",
				"🌶",
				24,
				5,
				{ { "30g", "30 g", 1 } },
				{ B.pratavio, B.quintal }
			),
			fam(
				"garam_masala",
				"grocery",
				"shelf",
				"🧂",
				24,
				8,
				{ { "40g", "40 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"sumac",
				"grocery",
				"shelf",
				"🧂",
				24,
				9,
				{ { "40g", "40 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"zaatar",
				"grocery",
				"shelf",
				"🧂",
				24,
				10,
				{ { "40g", "40 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"candied_fruit",
				"grocery",
				"shelf",
				"🍒",
				24,
				8,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"dried_mango",
				"grocery",
				"shelf",
				"🥭",
				24,
				11,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"dried_banana",
				"grocery",
				"shelf",
				"🍌",
				24,
				7,
				{ { "100g", "100 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"apple_chips",
				"grocery",
				"shelf",
				"🍎",
				24,
				8,
				{ { "50g", "50 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"coconut_chips",
				"grocery",
				"shelf",
				"🥥",
				24,
				8,
				{ { "50g", "50 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"yogurt_raisins",
				"grocery",
				"shelf",
				"🍇",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"chocolate_almonds",
				"grocery",
				"shelf",
				"🍫",
				24,
				13,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"peanut_candy",
				"grocery",
				"shelf",
				"🥜",
				24,
				4,
				{ { "japanese", "japonês", 1 }, { "sugar", "açucarado", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"marzipan",
				"grocery",
				"shelf",
				"🍬",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"nougat",
				"grocery",
				"shelf",
				"🍬",
				24,
				8,
				{ { "bar", "barra", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"licorice",
				"grocery",
				"shelf",
				"🍬",
				24,
				6,
				{ { "100g", "100 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"fruit_gummies",
				"grocery",
				"shelf",
				"🍬",
				24,
				5,
				{ { "sour", "azedinha", 1 }, { "sweet", "doce", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"hard_candy",
				"grocery",
				"shelf",
				"🍬",
				24,
				4,
				{ { "mint", "menta", 1 }, { "honey", "mel", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"chocolate_truffles",
				"grocery",
				"shelf",
				"🍫",
				12,
				19,
				{ { "box", "caixa", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"white_chocolate",
				"grocery",
				"shelf",
				"🍫",
				24,
				8,
				{ { "80g", "80 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"chocolate_wafer_bar",
				"grocery",
				"shelf",
				"🍫",
				24,
				3,
				{ { "bar", "barra", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"cocoa_nibs",
				"grocery",
				"shelf",
				"🍫",
				24,
				14,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"carob_bar",
				"grocery",
				"shelf",
				"🍫",
				24,
				7,
				{ { "bar", "barra", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"cooking_chocolate",
				"grocery",
				"shelf",
				"🍫",
				12,
				16,
				{ { "milk", "ao leite", 1 }, { "dark", "meio amargo", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"caramel_sauce",
				"grocery",
				"shelf",
				"🍮",
				12,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"chocolate_syrup",
				"grocery",
				"shelf",
				"🍫",
				12,
				9,
				{ { "280g", "280 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"strawberry_syrup",
				"grocery",
				"shelf",
				"🍓",
				12,
				9,
				{ { "280g", "280 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"grenadine",
				"drinks",
				"shelf",
				"🍒",
				12,
				12,
				{ { "700ml", "700 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"orange_concent",
				"drinks",
				"shelf",
				"🍊",
				12,
				8,
				{ { "500ml", "500 ml", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"cashew_concent",
				"drinks",
				"shelf",
				"🥤",
				12,
				8,
				{ { "500ml", "500 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"powdered_juice",
				"drinks",
				"shelf",
				"🥤",
				24,
				1,
				{ { "orange", "laranja", 1 }, { "grape", "uva", 1 }, { "lemon", "limão", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"coconut_water_can",
				"drinks",
				"fridge",
				"🥥",
				24,
				4,
				{ { "330ml", "330 ml", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"acerola_drink",
				"drinks",
				"fridge",
				"🥤",
				24,
				4,
				{ { "300ml", "300 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"peach_nectar",
				"drinks",
				"fridge",
				"🍑",
				12,
				6,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"pear_juice",
				"drinks",
				"fridge",
				"🍐",
				12,
				7,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"pomegranate_juice",
				"drinks",
				"fridge",
				"🥤",
				12,
				14,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"aloe_drink",
				"drinks",
				"fridge",
				"🥤",
				24,
				6,
				{ { "500ml", "500 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"bubble_tea",
				"drinks",
				"fridge",
				"🧋",
				24,
				8,
				{ { "milk", "leite", 1 }, { "taro", "taro", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"yerba_soda",
				"drinks",
				"fridge",
				"🥤",
				24,
				4,
				{ { "350ml", "350 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"ginger_beer",
				"drinks",
				"fridge",
				"🥤",
				24,
				5,
				{ { "275ml", "275 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"sparkling_juice",
				"drinks",
				"fridge",
				"🍾",
				12,
				14,
				{ { "grape", "uva", 1 }, { "apple", "maçã", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"protein_water",
				"drinks",
				"fridge",
				"💧",
				24,
				7,
				{ { "500ml", "500 ml", 1 } },
				{ B.bravana, B.nortense }
			),
			fam(
				"almond_drink_choc",
				"drinks",
				"fridge",
				"🥛",
				12,
				12,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"rice_drink",
				"drinks",
				"fridge",
				"🥛",
				12,
				10,
				{ { "1l", "1 L", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"buttermilk",
				"dairy",
				"fridge",
				"🥛",
				12,
				6,
				{ { "500ml", "500 ml", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"goat_milk",
				"dairy",
				"fridge",
				"🐐",
				12,
				12,
				{ { "1l", "1 L", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"a2_milk",
				"dairy",
				"fridge",
				"🥛",
				12,
				8,
				{ { "1l", "1 L", 1 } },
				{ B.quintal, B.ocaviva }
			),
			fam(
				"pudding_cup",
				"dairy",
				"fridge",
				"🍮",
				24,
				4,
				{ { "vanilla", "baunilha", 1 }, { "chocolate", "chocolate", 1 } },
				{ B.celia, B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"rice_pudding",
				"dairy",
				"fridge",
				"🍚",
				24,
				5,
				{ { "cinnamon", "canela", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"curau",
				"dairy",
				"fridge",
				"🌽",
				24,
				5,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.quintal }
			),
			fam(
				"cheese_spread",
				"dairy",
				"fridge",
				"🧀",
				24,
				6,
				{ { "herbs", "ervas", 1 }, { "bacon", "bacon", 1.1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"mascarpone",
				"dairy",
				"fridge",
				"🧀",
				12,
				19,
				{ { "250g", "250 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"feta",
				"dairy",
				"fridge",
				"🧀",
				12,
				18,
				{ { "200g", "200 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"halloumi",
				"dairy",
				"fridge",
				"🧀",
				12,
				24,
				{ { "250g", "250 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"pecorino",
				"dairy",
				"fridge",
				"🧀",
				12,
				29,
				{ { "150g", "150 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"gruyere",
				"dairy",
				"fridge",
				"🧀",
				12,
				32,
				{ { "150g", "150 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"string_cheese",
				"dairy",
				"fridge",
				"🧀",
				24,
				7,
				{ { "4un", "4 un", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"sliced_chicken",
				"dairy",
				"fridge",
				"🍗",
				12,
				11,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"bologna",
				"dairy",
				"fridge",
				"🥩",
				12,
				7,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"chorizo",
				"dairy",
				"fridge",
				"🌭",
				12,
				16,
				{ { "250g", "250 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"pastrami",
				"dairy",
				"fridge",
				"🥩",
				12,
				22,
				{ { "100g", "100 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"frozen_pao_frances",
				"frozen",
				"freezer",
				"🥖",
				12,
				11,
				{ { "1kg", "1 kg", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_croissant",
				"frozen",
				"freezer",
				"🥐",
				12,
				16,
				{ { "6un", "6 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_waffles_choc",
				"frozen",
				"freezer",
				"🧇",
				12,
				14,
				{ { "6un", "6 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_crepes",
				"frozen",
				"freezer",
				"🥞",
				12,
				15,
				{ { "cheese", "queijo", 1 }, { "chicken", "frango", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_mac_cheese",
				"frozen",
				"freezer",
				"🧀",
				12,
				13,
				{ { "350g", "350 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_stroganoff",
				"frozen",
				"freezer",
				"🍲",
				12,
				15,
				{ { "350g", "350 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"escondidinho",
				"frozen",
				"freezer",
				"🥘",
				12,
				16,
				{ { "beef", "carne-seca", 1 }, { "chick", "frango", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_yakisoba",
				"frozen",
				"freezer",
				"🍜",
				12,
				16,
				{ { "chicken", "frango", 1 }, { "beef", "carne", 1.1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_gyoza",
				"frozen",
				"freezer",
				"🥟",
				12,
				18,
				{ { "pork", "porco", 1 }, { "veg", "legumes", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_spring_rolls",
				"frozen",
				"freezer",
				"🥟",
				12,
				16,
				{ { "veg", "legumes", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_onion_rings",
				"frozen",
				"freezer",
				"🧅",
				12,
				12,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_hash_browns",
				"frozen",
				"freezer",
				"🥔",
				12,
				13,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"sweet_potato_fz",
				"frozen",
				"freezer",
				"🍠",
				12,
				14,
				{ { "fries", "palito", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_cauliflower",
				"frozen",
				"freezer",
				"🥦",
				12,
				9,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_mixed_fruit",
				"frozen",
				"freezer",
				"🍓",
				12,
				14,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"chicken_strips",
				"frozen",
				"freezer",
				"🍗",
				12,
				18,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"chicken_burger_fz",
				"frozen",
				"freezer",
				"🍔",
				12,
				11,
				{ { "4un", "4 un", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_pork_ribs",
				"frozen",
				"freezer",
				"🍖",
				12,
				32,
				{ { "bbq", "barbecue", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_mussels",
				"frozen",
				"freezer",
				"🦪",
				12,
				24,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"ice_cream_bar_box",
				"frozen",
				"freezer",
				"🍦",
				12,
				19,
				{ { "6un", "6 un", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"sorbet",
				"frozen",
				"freezer",
				"🍨",
				12,
				16,
				{ { "lemon", "limão", 1 }, { "mango", "manga", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"acai_tub",
				"frozen",
				"freezer",
				"🍧",
				12,
				24,
				{ { "1l", "1 L", 1 }, { "banana", "com banana", 1.05 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"oven_cleaner_gel",
				"household",
				"shelf",
				"🧴",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"carpet_shampoo",
				"household",
				"shelf",
				"🧴",
				12,
				16,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"leather_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				19,
				{ { "200ml", "200 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"tile_grout_cleaner",
				"household",
				"shelf",
				"🧴",
				12,
				12,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"pine_cleaner",
				"household",
				"shelf",
				"🌲",
				12,
				7,
				{ { "1l", "1 L", 1 }, { "2l", "2 L", 1.8 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"bar_soap_laundry",
				"household",
				"shelf",
				"🧼",
				24,
				6,
				{ { "5un", "5 un", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"liquid_detergent",
				"household",
				"shelf",
				"🧴",
				12,
				18,
				{ { "3l", "3 L", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"delicates_wash",
				"household",
				"shelf",
				"🧴",
				12,
				16,
				{ { "500ml", "500 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"vacuum_bags",
				"household",
				"shelf",
				"🧹",
				12,
				14,
				{ { "3un", "3 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"lint_brush",
				"household",
				"shelf",
				"🧽",
				24,
				6,
				{ { "std", "padrão", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"shoe_deodorizer",
				"household",
				"shelf",
				"👟",
				24,
				9,
				{ { "spray", "spray", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"moth_balls",
				"household",
				"shelf",
				"🧴",
				24,
				5,
				{ { "cedar", "cedro", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"ant_bait",
				"household",
				"shelf",
				"🐜",
				24,
				8,
				{ { "4un", "4 iscas", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"cockroach_gel",
				"household",
				"shelf",
				"🐜",
				24,
				11,
				{ { "10g", "10 g", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"fly_swatter",
				"household",
				"shelf",
				"🐝",
				24,
				5,
				{ { "std", "padrão", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"mouse_trap",
				"household",
				"shelf",
				"🐭",
				24,
				7,
				{ { "2un", "2 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"aluminum_trays",
				"household",
				"shelf",
				"🥘",
				24,
				6,
				{ { "3un", "3 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"paper_plates",
				"household",
				"shelf",
				"🍽",
				24,
				5,
				{ { "10un", "10 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"plastic_cutlery",
				"household",
				"shelf",
				"🍴",
				24,
				4,
				{ { "50un", "50 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"drinking_straws",
				"household",
				"shelf",
				"🥤",
				24,
				3,
				{ { "paper", "papel", 1 }, { "reusable", "reutilizável", 3 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"cupcake_toppers",
				"household",
				"shelf",
				"🧁",
				24,
				5,
				{ { "std", "padrão", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"toothpicks",
				"household",
				"shelf",
				"🥢",
				24,
				2,
				{ { "200un", "200 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"skewers",
				"household",
				"shelf",
				"🍢",
				24,
				4,
				{ { "50un", "50 un", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"chopsticks",
				"household",
				"shelf",
				"🥢",
				24,
				6,
				{ { "10pr", "10 pares", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"ice_cream_scoop",
				"household",
				"shelf",
				"🍨",
				12,
				14,
				{ { "steel", "inox", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"whisk",
				"household",
				"shelf",
				"🥄",
				12,
				9,
				{ { "steel", "inox", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"ladle",
				"household",
				"shelf",
				"🥄",
				12,
				11,
				{ { "nylon", "náilon", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"colander",
				"household",
				"shelf",
				"🍝",
				12,
				16,
				{ { "plastic", "plástico", 1 }, { "steel", "inox", 1.8 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"mixing_bowls",
				"household",
				"shelf",
				"🥣",
				12,
				24,
				{ { "3un", "3 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"glass_jars",
				"household",
				"shelf",
				"🥫",
				12,
				18,
				{ { "3un", "3 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"tea_towels",
				"household",
				"shelf",
				"🧺",
				24,
				12,
				{ { "3un", "3 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"oven_mitt",
				"household",
				"shelf",
				"🧤",
				24,
				9,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"apron",
				"household",
				"shelf",
				"👕",
				12,
				16,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"hair_diffuser",
				"personal",
				"shelf",
				"💇",
				12,
				19,
				{ { "universal", "universal", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"heat_protector",
				"personal",
				"shelf",
				"💇",
				12,
				22,
				{ { "150ml", "150 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_ampoule",
				"personal",
				"shelf",
				"💇",
				24,
				6,
				{ { "15ml", "15 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"anti_dandruff",
				"personal",
				"shelf",
				"🧴",
				12,
				19,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"purple_shampoo",
				"personal",
				"shelf",
				"🧴",
				12,
				24,
				{ { "250ml", "250 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"men_face_wash",
				"personal",
				"shelf",
				"🧔",
				12,
				16,
				{ { "150ml", "150 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"shaving_gel",
				"personal",
				"shelf",
				"🧔",
				12,
				14,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"razor_blades",
				"personal",
				"shelf",
				"🧔",
				24,
				22,
				{ { "4un", "4 un", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"body_mist",
				"personal",
				"shelf",
				"🌸",
				12,
				22,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"roll_on_kids",
				"personal",
				"shelf",
				"🧴",
				24,
				9,
				{ { "50ml", "50 ml", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"whitening_strips",
				"personal",
				"shelf",
				"🦷",
				12,
				49,
				{ { "14un", "14 un", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"interdental_brush",
				"personal",
				"shelf",
				"🦷",
				24,
				11,
				{ { "6un", "6 un", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"denture_tablets",
				"personal",
				"shelf",
				"🦷",
				24,
				14,
				{ { "30un", "30 un", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"menstrual_cup",
				"personal",
				"shelf",
				"🌸",
				12,
				49,
				{ { "s", "pequeno", 1 }, { "m", "médio", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"panty_liners",
				"personal",
				"shelf",
				"🌸",
				24,
				6,
				{ { "20un", "20 un", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"tampons",
				"personal",
				"shelf",
				"🌸",
				24,
				12,
				{ { "16un", "16 un", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"foot_spray",
				"personal",
				"shelf",
				"🦶",
				12,
				14,
				{ { "150ml", "150 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"sanitizer_spray",
				"personal",
				"shelf",
				"🧴",
				24,
				8,
				{ { "60ml", "60 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"makeup_brushes",
				"personal",
				"shelf",
				"💄",
				12,
				34,
				{ { "5un", "5 un", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"setting_spray",
				"personal",
				"shelf",
				"💄",
				12,
				29,
				{ { "100ml", "100 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"lip_gloss",
				"personal",
				"shelf",
				"💄",
				24,
				14,
				{ { "clear", "transparente", 1 }, { "pink", "rosa", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"eyebrow_pencil",
				"personal",
				"shelf",
				"💄",
				24,
				13,
				{ { "brown", "castanho", 1 }, { "black", "preto", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"polish_remover",
				"personal",
				"shelf",
				"💅",
				24,
				7,
				{ { "100ml", "100 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"pain_patch",
				"pharmacy",
				"shelf",
				"🩹",
				12,
				19,
				{ { "5un", "5 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"cold_sore_cream",
				"pharmacy",
				"shelf",
				"💊",
				12,
				16,
				{ { "10g", "10 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"nasal_strips",
				"pharmacy",
				"shelf",
				"👃",
				24,
				14,
				{ { "10un", "10 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"motion_sickness",
				"pharmacy",
				"shelf",
				"💊",
				24,
				11,
				{ { "10cp", "10 comp.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"antidiarrheal",
				"pharmacy",
				"shelf",
				"💊",
				24,
				12,
				{ { "12cp", "12 comp.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"laxative",
				"pharmacy",
				"shelf",
				"💊",
				24,
				10,
				{ { "20cp", "20 comp.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"ear_plugs",
				"pharmacy",
				"shelf",
				"👂",
				24,
				8,
				{ { "4pr", "4 pares", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"hand_splint",
				"pharmacy",
				"shelf",
				"🩹",
				12,
				34,
				{ { "m", "M", 1 }, { "g", "G", 1 } },
				{ B.vitalis }
			),
			fam(
				"knee_brace",
				"pharmacy",
				"shelf",
				"🩹",
				12,
				39,
				{ { "m", "M", 1 }, { "g", "G", 1 } },
				{ B.vitalis }
			),
			fam(
				"first_aid_kit",
				"pharmacy",
				"shelf",
				"🩹",
				12,
				39,
				{ { "home", "doméstico", 1 }, { "car", "carro", 0.8 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"micropore_tape",
				"pharmacy",
				"shelf",
				"🩹",
				24,
				6,
				{ { "25cm", "2,5 cm", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"syringe",
				"pharmacy",
				"shelf",
				"💉",
				24,
				2,
				{ { "5ml", "5 ml", 1 }, { "10ml", "10 ml", 1.2 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"measuring_cup_med",
				"pharmacy",
				"shelf",
				"💊",
				24,
				3,
				{ { "std", "padrão", 1 } },
				{ B.vitalis }
			),
			fam(
				"cat_litter_silica",
				"pet",
				"shelf",
				"🐱",
				12,
				24,
				{ { "18kg", "1,8 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"cat_scratcher_card",
				"pet",
				"shelf",
				"🐱",
				12,
				19,
				{ { "std", "padrão", 1 } },
				{ B.petuxa }
			),
			fam(
				"cat_wand",
				"pet",
				"shelf",
				"🐱",
				24,
				9,
				{ { "feather", "penas", 1 } },
				{ B.petuxa }
			),
			fam(
				"catnip",
				"pet",
				"shelf",
				"🌿",
				24,
				7,
				{ { "10g", "10 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"dog_chew_toy",
				"pet",
				"shelf",
				"🐶",
				24,
				14,
				{ { "bone", "osso", 1 }, { "ring", "argola", 1 } },
				{ B.petuxa }
			),
			fam(
				"dog_raincoat",
				"pet",
				"shelf",
				"🐶",
				12,
				29,
				{ { "p", "P", 1 }, { "m", "M", 1.1 } },
				{ B.petuxa }
			),
			fam(
				"dog_collar",
				"pet",
				"shelf",
				"🐶",
				12,
				16,
				{ { "p", "P", 1 }, { "m", "M", 1 }, { "g", "G", 1.1 } },
				{ B.petuxa }
			),
			fam(
				"pet_id_tag",
				"pet",
				"shelf",
				"🐶",
				24,
				9,
				{ { "bone", "osso", 1 } },
				{ B.petuxa }
			),
			fam(
				"pet_vitamin",
				"pet",
				"shelf",
				"💊",
				12,
				24,
				{ { "60cp", "60 comp.", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_dental_gel",
				"pet",
				"shelf",
				"🦷",
				12,
				19,
				{ { "70g", "70 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"aquarium_filter",
				"pet",
				"shelf",
				"🐟",
				12,
				39,
				{ { "small", "pequeno", 1 } },
				{ B.petuxa }
			),
			fam(
				"water_conditioner",
				"pet",
				"shelf",
				"🐟",
				12,
				14,
				{ { "100ml", "100 ml", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"bird_mineral_block",
				"pet",
				"shelf",
				"🐦",
				24,
				6,
				{ { "std", "padrão", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"ferret_food",
				"pet",
				"shelf",
				"🐾",
				12,
				22,
				{ { "500g", "500 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"file_box",
				"stationery",
				"shelf",
				"📦",
				12,
				12,
				{ { "std", "padrão", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"desk_organizer",
				"stationery",
				"shelf",
				"🗂",
				12,
				22,
				{ { "std", "padrão", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"pen_holder",
				"stationery",
				"shelf",
				"🖊",
				24,
				9,
				{ { "mesh", "tela", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"rubber_bands",
				"stationery",
				"shelf",
				"📎",
				24,
				3,
				{ { "100g", "100 g", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"push_pins",
				"stationery",
				"shelf",
				"📌",
				24,
				4,
				{ { "50un", "50 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"cork_board",
				"stationery",
				"shelf",
				"📌",
				12,
				24,
				{ { "40x60", "40×60 cm", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"dry_erase_board",
				"stationery",
				"shelf",
				"📋",
				12,
				29,
				{ { "40x60", "40×60 cm", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"laminating_sheets",
				"stationery",
				"shelf",
				"📄",
				24,
				12,
				{ { "a4", "A4 · 10 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"carbon_paper",
				"stationery",
				"shelf",
				"📄",
				24,
				4,
				{ { "10un", "10 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"glitter_pens",
				"stationery",
				"shelf",
				"🖊",
				24,
				11,
				{ { "6col", "6 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"calligraphy_set",
				"stationery",
				"shelf",
				"🖋",
				12,
				29,
				{ { "std", "padrão", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"tracing_paper",
				"stationery",
				"shelf",
				"📄",
				24,
				7,
				{ { "a4", "A4 · 50 fl", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"kraft_paper",
				"stationery",
				"shelf",
				"📄",
				24,
				6,
				{ { "roll", "rolo", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"cardstock",
				"stationery",
				"shelf",
				"📄",
				24,
				9,
				{ { "a4", "A4 · 50 fl", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"felt_sheets",
				"stationery",
				"shelf",
				"🧶",
				24,
				8,
				{ { "10col", "10 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"yarn",
				"stationery",
				"shelf",
				"🧶",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"knitting_needles",
				"stationery",
				"shelf",
				"🧶",
				24,
				11,
				{ { "5mm", "5 mm", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"hot_glue_sticks",
				"stationery",
				"shelf",
				"📎",
				24,
				6,
				{ { "10un", "10 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"jigsaw_1000",
				"toys",
				"shelf",
				"🧩",
				12,
				39,
				{ { "city", "cidade", 1 }, { "nature", "paisagem", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"strategy_game",
				"toys",
				"shelf",
				"🎲",
				12,
				69,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"word_game",
				"toys",
				"shelf",
				"🔤",
				12,
				49,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"trivia_game",
				"toys",
				"shelf",
				"❓",
				12,
				59,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"stacking_tower",
				"toys",
				"shelf",
				"🧱",
				12,
				34,
				{ { "wood", "madeira", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"shape_sorter",
				"toys",
				"shelf",
				"🔷",
				12,
				29,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"stacking_cups",
				"toys",
				"shelf",
				"🥤",
				12,
				19,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"baby_rattle",
				"toys",
				"shelf",
				"👶",
				24,
				12,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"activity_book",
				"toys",
				"shelf",
				"📘",
				24,
				14,
				{ { "stickers", "adesivos", 1 }, { "maze", "labirintos", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"coloring_book",
				"toys",
				"shelf",
				"📕",
				24,
				9,
				{ { "animals", "animais", 1 }, { "city", "cidade", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"play_dough",
				"toys",
				"shelf",
				"🎨",
				24,
				14,
				{ { "6col", "6 cores", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"sand_kinetic",
				"toys",
				"shelf",
				"⏳",
				12,
				29,
				{ { "500g", "500 g", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"toy_robot",
				"toys",
				"shelf",
				"🤖",
				12,
				79,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"walkie_talkie",
				"toys",
				"shelf",
				"📻",
				12,
				59,
				{ { "pair", "par", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"roller_skates",
				"toys",
				"shelf",
				"⛸",
				12,
				129,
				{ { "30_33", "30-33", 1 }, { "34_37", "34-37", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"skateboard_mini",
				"toys",
				"shelf",
				"🏄",
				12,
				89,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"swim_goggles",
				"toys",
				"shelf",
				"🏊",
				24,
				16,
				{ { "kids", "infantil", 1 }, { "adult", "adulto", 1.2 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"inflatable_ring",
				"toys",
				"shelf",
				"🏊",
				12,
				19,
				{ { "kids", "infantil", 1 } },
				{ B.brincalar, B.ludo }
			),
		},
	},
	{
		-- Lote L12: tamanhos família e embalagens econômicas dos básicos, mercearia fina, bebidas, frios, congelados, limpeza, higiene, farmácia, pet, escola e lazer.
		id = "L12",
		families = {
			fam(
				"rice_bulk",
				"grocery",
				"shelf",
				"🍚",
				4,
				38,
				{ { "5kg", "5 kg", 1 }, { "10kg", "10 kg", 1.9 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"beans_bulk",
				"grocery",
				"shelf",
				"🥣",
				6,
				32,
				{ { "3kg", "3 kg", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"sugar_bulk",
				"grocery",
				"shelf",
				"🧂",
				4,
				22,
				{ { "5kg", "5 kg", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"flour_bulk",
				"grocery",
				"shelf",
				"🌾",
				4,
				24,
				{ { "5kg", "5 kg", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"oil_bulk",
				"grocery",
				"shelf",
				"🛢",
				6,
				39,
				{ { "5l", "5 L", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"coffee_bulk",
				"grocery",
				"shelf",
				"☕",
				6,
				44,
				{ { "1kg", "1 kg", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"milk_powder_bulk",
				"grocery",
				"shelf",
				"🥛",
				6,
				54,
				{ { "800g", "800 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"pasta_family",
				"grocery",
				"shelf",
				"🍝",
				12,
				9,
				{ { "1kg", "1 kg", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"cereal_family",
				"grocery",
				"shelf",
				"🥣",
				8,
				24,
				{ { "1kg", "1 kg", 1 } },
				{ B.pratavio, B.quintal, B.nortense, B.lumare }
			),
			fam(
				"cookies_family",
				"grocery",
				"shelf",
				"🍪",
				12,
				12,
				{ { "choc", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"crackers_family",
				"grocery",
				"shelf",
				"🍘",
				12,
				11,
				{ { "800g", "800 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"detergent_bulk",
				"household",
				"shelf",
				"🧴",
				6,
				24,
				{ { "5l", "5 L", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"bleach_bulk",
				"household",
				"shelf",
				"🧴",
				6,
				18,
				{ { "5l", "5 L", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"softener_bulk",
				"household",
				"shelf",
				"🧴",
				6,
				29,
				{ { "5l", "5 L", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"toilet_paper_bulk",
				"household",
				"shelf",
				"🧻",
				4,
				39,
				{ { "30r", "30 rolos", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"paper_towel_bulk",
				"household",
				"shelf",
				"🧻",
				6,
				24,
				{ { "12r", "12 rolos", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"trash_bags_bulk",
				"household",
				"shelf",
				"🗑",
				12,
				19,
				{ { "100l", "100 L · 50 un", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"diapers_mega",
				"personal",
				"shelf",
				"👶",
				4,
				79,
				{ { "m", "M", 1 }, { "g", "G", 1 }, { "xg", "XG", 1.1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"wipes_bulk",
				"personal",
				"shelf",
				"👶",
				12,
				24,
				{ { "4x50", "4 × 50 un", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"dog_food_bulk",
				"pet",
				"shelf",
				"🐶",
				2,
				129,
				{ { "15kg", "15 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"cat_food_bulk",
				"pet",
				"shelf",
				"🐱",
				2,
				119,
				{ { "10kg", "10 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"water_gallon",
				"drinks",
				"shelf",
				"💧",
				4,
				9,
				{ { "5l", "5 L", 1 }, { "20l", "20 L", 3 } },
				{ B.brisamar, B.lumare, B.bravana, B.nortense }
			),
			fam(
				"soda_2l",
				"drinks",
				"fridge",
				"🥤",
				6,
				8,
				{ { "cola", "cola", 1 }, { "orange", "laranja", 1 }, { "guarana", "guaraná", 1 } },
				{ B.brisamar, B.lumare, B.bravana, B.nortense }
			),
			fam(
				"juice_box_kids",
				"drinks",
				"shelf",
				"🧃",
				24,
				2,
				{ { "apple", "maçã", 1 }, { "grape", "uva", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"truffle_oil",
				"grocery",
				"shelf",
				"🛢",
				12,
				39,
				{ { "100ml", "100 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"walnut_oil",
				"grocery",
				"shelf",
				"🛢",
				12,
				34,
				{ { "250ml", "250 ml", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"avocado_oil",
				"grocery",
				"shelf",
				"🥑",
				12,
				32,
				{ { "250ml", "250 ml", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"grapeseed_oil",
				"grocery",
				"shelf",
				"🍇",
				12,
				24,
				{ { "500ml", "500 ml", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"apple_vinegar",
				"grocery",
				"shelf",
				"🍎",
				12,
				9,
				{ { "500ml", "500 ml", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"rice_vinegar",
				"grocery",
				"shelf",
				"🍚",
				12,
				11,
				{ { "300ml", "300 ml", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"fleur_de_sel",
				"grocery",
				"shelf",
				"🧂",
				24,
				19,
				{ { "125g", "125 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"smoked_salt",
				"grocery",
				"shelf",
				"🧂",
				24,
				14,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"herb_salt",
				"grocery",
				"shelf",
				"🧂",
				24,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"black_garlic",
				"grocery",
				"shelf",
				"🧄",
				24,
				16,
				{ { "50g", "50 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"capers_salt",
				"grocery",
				"shelf",
				"🥫",
				24,
				18,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"olive_tapenade",
				"grocery",
				"shelf",
				"🥫",
				12,
				16,
				{ { "180g", "180 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"duck_pate",
				"grocery",
				"shelf",
				"🥫",
				12,
				29,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"foie_style_mousse",
				"grocery",
				"shelf",
				"🥫",
				12,
				26,
				{ { "100g", "100 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"artisan_pasta",
				"grocery",
				"shelf",
				"🍝",
				12,
				19,
				{ { "500g", "500 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"panko",
				"grocery",
				"shelf",
				"🍞",
				24,
				9,
				{ { "200g", "200 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"tempura_flour",
				"grocery",
				"shelf",
				"🍤",
				24,
				9,
				{ { "500g", "500 g", 1 } },
				{ B.nortense, B.lumare }
			),
			fam(
				"pizza_flour",
				"grocery",
				"shelf",
				"🍕",
				12,
				14,
				{ { "1kg", "1 kg", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"semolina",
				"grocery",
				"shelf",
				"🌾",
				24,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"chestnut_flour",
				"grocery",
				"shelf",
				"🌰",
				12,
				22,
				{ { "500g", "500 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"coconut_flour",
				"grocery",
				"shelf",
				"🥥",
				12,
				16,
				{ { "500g", "500 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"psyllium",
				"grocery",
				"shelf",
				"🌾",
				24,
				19,
				{ { "200g", "200 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"agar_agar",
				"grocery",
				"shelf",
				"🍮",
				24,
				14,
				{ { "50g", "50 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"erythritol",
				"grocery",
				"shelf",
				"🧂",
				12,
				22,
				{ { "500g", "500 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"stevia",
				"grocery",
				"shelf",
				"🌿",
				24,
				12,
				{ { "80ml", "80 ml", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"rice_syrup",
				"grocery",
				"shelf",
				"🍯",
				12,
				16,
				{ { "350g", "350 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"molasses",
				"grocery",
				"shelf",
				"🍯",
				12,
				11,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"crunchy_pb",
				"grocery",
				"shelf",
				"🥜",
				12,
				16,
				{ { "500g", "500 g", 1 } },
				{ B.pratavio, B.quintal, B.nortense, B.lumare }
			),
			fam(
				"almond_butter",
				"grocery",
				"shelf",
				"🥜",
				12,
				34,
				{ { "250g", "250 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"cashew_butter",
				"grocery",
				"shelf",
				"🥜",
				12,
				32,
				{ { "250g", "250 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"vegan_hazelnut",
				"grocery",
				"shelf",
				"🌰",
				12,
				24,
				{ { "250g", "250 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"protein_granola",
				"grocery",
				"shelf",
				"🥣",
				12,
				22,
				{ { "300g", "300 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"overnight_oats",
				"grocery",
				"shelf",
				"🥣",
				12,
				14,
				{ { "cocoa", "cacau", 1 }, { "berries", "frutas vermelhas", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"instant_porridge",
				"grocery",
				"shelf",
				"🥣",
				24,
				4,
				{ { "apple", "maçã e canela", 1 }, { "banana", "banana", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"cup_noodles",
				"grocery",
				"shelf",
				"🍜",
				24,
				4,
				{ { "chicken", "galinha", 1 }, { "beef", "carne", 1 }, { "veg", "legumes", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"rice_cup_ready",
				"grocery",
				"shelf",
				"🍚",
				24,
				7,
				{ { "white", "branco", 1 }, { "brown", "integral", 1.1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"tuna_salad_can",
				"grocery",
				"shelf",
				"🐟",
				24,
				9,
				{ { "corn", "com milho", 1 }, { "veg", "com legumes", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"sardine_tomato",
				"grocery",
				"shelf",
				"🐟",
				24,
				6,
				{ { "125g", "125 g", 1 } },
				{ B.celia, B.pratavio, B.quintal }
			),
			fam(
				"salmon_pate",
				"grocery",
				"shelf",
				"🐟",
				24,
				9,
				{ { "100g", "100 g", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"cold_brew_tea",
				"drinks",
				"fridge",
				"🍵",
				12,
				8,
				{ { "hibiscus", "hibisco", 1 }, { "green", "chá verde", 1 } },
				{ B.lumare, B.bravana, B.nortense }
			),
			fam(
				"matcha_powder",
				"grocery",
				"shelf",
				"🍵",
				12,
				34,
				{ { "50g", "50 g", 1 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"hot_chocolate_mix",
				"grocery",
				"shelf",
				"☕",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.celia, B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"coffee_specialty",
				"grocery",
				"shelf",
				"☕",
				12,
				39,
				{ { "250g", "250 g", 1 }, { "1kg", "1 kg", 3.6 } },
				{ B.bravana, B.ocaviva }
			),
			fam(
				"coffee_pods_soft",
				"grocery",
				"shelf",
				"☕",
				12,
				19,
				{ { "10un", "10 sachês", 1 } },
				{ B.pratavio, B.quintal, B.nortense }
			),
			fam(
				"tea_assortment",
				"grocery",
				"shelf",
				"🍵",
				12,
				19,
				{ { "box", "caixa sortida", 1 } },
				{ B.lumare, B.bravana, B.ocaviva }
			),
			fam(
				"iced_tea_powder",
				"drinks",
				"shelf",
				"🍋",
				24,
				6,
				{ { "200g", "200 g", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"tonic_light",
				"drinks",
				"fridge",
				"🥤",
				24,
				4,
				{ { "350ml", "350 ml", 1 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"lime_soda",
				"drinks",
				"fridge",
				"🍋",
				24,
				4,
				{ { "350ml", "350 ml", 1 }, { "2l", "2 L", 2.6 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"apple_soda",
				"drinks",
				"fridge",
				"🍎",
				24,
				4,
				{ { "350ml", "350 ml", 1 } },
				{ B.brisamar, B.lumare, B.bravana }
			),
			fam(
				"pineapple_soda",
				"drinks",
				"fridge",
				"🍍",
				24,
				4,
				{ { "350ml", "350 ml", 1 } },
				{ B.brisamar, B.lumare }
			),
			fam(
				"glass_water",
				"drinks",
				"fridge",
				"💧",
				24,
				5,
				{ { "still", "sem gás", 1 }, { "sparkling", "com gás", 1.05 } },
				{ B.lumare, B.bravana }
			),
			fam(
				"energy_drink_zero",
				"drinks",
				"fridge",
				"⚡",
				24,
				8,
				{ { "250ml", "250 ml", 1 }, { "473ml", "473 ml", 1.6 } },
				{ B.bravana, B.nortense }
			),
			fam(
				"fruit_dairy_drink",
				"dairy",
				"fridge",
				"🥛",
				24,
				4,
				{ { "straw", "morango", 1 }, { "peach", "pêssego", 1 } },
				{ B.celia, B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"chocolate_milk_box",
				"dairy",
				"shelf",
				"🥛",
				24,
				3,
				{ { "200ml", "200 ml", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"cheese_slices",
				"dairy",
				"fridge",
				"🧀",
				12,
				9,
				{ { "mozzarella", "muçarela", 1 }, { "prato", "prato", 1 } },
				{ B.celia, B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"grated_mozzarella",
				"dairy",
				"fridge",
				"🧀",
				12,
				12,
				{ { "200g", "200 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"cream_cheese_bar",
				"dairy",
				"fridge",
				"🧀",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"fresh_cream",
				"dairy",
				"fridge",
				"🥛",
				12,
				12,
				{ { "500ml", "500 ml", 1 } },
				{ B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"kefir_drink",
				"dairy",
				"fridge",
				"🥛",
				12,
				9,
				{ { "plain", "natural", 1 }, { "berries", "frutas vermelhas", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"protein_yogurt",
				"dairy",
				"fridge",
				"🥛",
				24,
				7,
				{ { "vanilla", "baunilha", 1 }, { "straw", "morango", 1 } },
				{ B.celia, B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"vegan_yogurt",
				"dairy",
				"fridge",
				"🥥",
				12,
				9,
				{ { "coconut", "coco", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"vegan_butter",
				"dairy",
				"fridge",
				"🧈",
				12,
				14,
				{ { "250g", "250 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"smoked_sausage",
				"dairy",
				"fridge",
				"🌭",
				12,
				14,
				{ { "calabresa", "calabresa", 1 }, { "paio", "paio", 1.1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"hot_dog_sausage",
				"dairy",
				"fridge",
				"🌭",
				12,
				9,
				{ { "500g", "500 g", 1 }, { "1kg", "1 kg", 1.8 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"turkey_ham",
				"dairy",
				"fridge",
				"🥩",
				12,
				11,
				{ { "200g", "200 g", 1 } },
				{ B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"salami_italian",
				"dairy",
				"fridge",
				"🥩",
				12,
				22,
				{ { "100g", "100 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"coppa",
				"dairy",
				"fridge",
				"🥩",
				12,
				26,
				{ { "100g", "100 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"bresaola",
				"dairy",
				"fridge",
				"🥩",
				12,
				32,
				{ { "80g", "80 g", 1 } },
				{ B.ocaviva, B.lumare }
			),
			fam(
				"fresh_gnocchi",
				"dairy",
				"fridge",
				"🥔",
				12,
				12,
				{ { "500g", "500 g", 1 } },
				{ B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"fresh_ravioli",
				"dairy",
				"fridge",
				"🍝",
				12,
				16,
				{ { "ricotta", "ricota", 1 }, { "meat", "carne", 1.1 } },
				{ B.quintal, B.ocaviva, B.lumare }
			),
			fam(
				"pastel_dough",
				"dairy",
				"fridge",
				"🥟",
				12,
				8,
				{ { "500g", "500 g", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"pie_crust",
				"dairy",
				"fridge",
				"🥧",
				12,
				9,
				{ { "std", "padrão", 1 } },
				{ B.celia, B.quintal, B.ocaviva }
			),
			fam(
				"frozen_pizza_mini",
				"frozen",
				"freezer",
				"🍕",
				12,
				12,
				{ { "4un", "4 un", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_calzone",
				"frozen",
				"freezer",
				"🍕",
				12,
				12,
				{ { "ham", "presunto e queijo", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_quiche",
				"frozen",
				"freezer",
				"🥧",
				12,
				16,
				{ { "lorraine", "lorraine", 1 }, { "leek", "alho-poró", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_risotto",
				"frozen",
				"freezer",
				"🍚",
				12,
				16,
				{ { "mushroom", "cogumelos", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_feijoada",
				"frozen",
				"freezer",
				"🍲",
				12,
				18,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_moqueca",
				"frozen",
				"freezer",
				"🍲",
				12,
				24,
				{ { "fish", "peixe", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_soup",
				"frozen",
				"freezer",
				"🍲",
				12,
				11,
				{ { "pumpkin", "abóbora", 1 }, { "pea", "ervilha", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_falafel",
				"frozen",
				"freezer",
				"🥙",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"veggie_nuggets",
				"frozen",
				"freezer",
				"🥦",
				12,
				14,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"cheese_sticks_fz",
				"frozen",
				"freezer",
				"🧀",
				12,
				15,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_churros",
				"frozen",
				"freezer",
				"🍩",
				12,
				14,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_brownie",
				"frozen",
				"freezer",
				"🍫",
				12,
				16,
				{ { "6un", "6 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"breaded_tilapia",
				"frozen",
				"freezer",
				"🐟",
				12,
				19,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_hake",
				"frozen",
				"freezer",
				"🐟",
				12,
				22,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"whole_chicken_fz",
				"frozen",
				"freezer",
				"🍗",
				6,
				24,
				{ { "2kg", "2 kg", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"drumettes_fz",
				"frozen",
				"freezer",
				"🍗",
				12,
				16,
				{ { "1kg", "1 kg", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_ground_beef",
				"frozen",
				"freezer",
				"🥩",
				12,
				22,
				{ { "500g", "500 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_pork_loin",
				"frozen",
				"freezer",
				"🥩",
				12,
				26,
				{ { "1kg", "1 kg", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_green_beans",
				"frozen",
				"freezer",
				"🥦",
				12,
				8,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_kale",
				"frozen",
				"freezer",
				"🥬",
				12,
				7,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"frozen_pineapple",
				"frozen",
				"freezer",
				"🍍",
				12,
				11,
				{ { "400g", "400 g", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"frozen_cherries",
				"frozen",
				"freezer",
				"🍒",
				12,
				19,
				{ { "300g", "300 g", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"ice_cream_mochi",
				"frozen",
				"freezer",
				"🍡",
				12,
				24,
				{ { "6un", "6 un", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"ice_cream_vegan",
				"frozen",
				"freezer",
				"🍨",
				12,
				22,
				{ { "choc", "chocolate", 1 }, { "vanilla", "baunilha", 1 } },
				{ B.brisamar, B.nortense }
			),
			fam(
				"ice_cream_2l",
				"frozen",
				"freezer",
				"🍨",
				6,
				24,
				{ { "napolitano", "napolitano", 1 }, { "flakes", "flocos", 1 } },
				{ B.brisamar, B.nortense, B.quintal }
			),
			fam(
				"bathroom_spray_foam",
				"household",
				"shelf",
				"🧴",
				12,
				13,
				{ { "500ml", "500 ml", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"kitchen_spray",
				"household",
				"shelf",
				"🧴",
				12,
				11,
				{ { "500ml", "500 ml", 1 }, { "refill", "refil", 0.8 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"disinfectant_wipes",
				"household",
				"shelf",
				"🧻",
				12,
				12,
				{ { "50un", "50 un", 1 } },
				{ B.limpax, B.brisol, B.aurel }
			),
			fam(
				"floor_wax",
				"household",
				"shelf",
				"🧴",
				12,
				14,
				{ { "750ml", "750 ml", 1 } },
				{ B.limpax, B.brisol }
			),
			fam(
				"rust_remover",
				"household",
				"shelf",
				"🧴",
				12,
				16,
				{ { "200ml", "200 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"wd_lubricant",
				"household",
				"shelf",
				"🧴",
				12,
				19,
				{ { "300ml", "300 ml", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"super_glue",
				"household",
				"shelf",
				"💧",
				24,
				7,
				{ { "3g", "3 g", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"duct_tape",
				"household",
				"shelf",
				"📦",
				24,
				12,
				{ { "10m", "10 m", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"masking_tape",
				"household",
				"shelf",
				"📦",
				24,
				6,
				{ { "25m", "25 m", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"packing_tape",
				"household",
				"shelf",
				"📦",
				24,
				7,
				{ { "45m", "45 m", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"screwdriver_set",
				"household",
				"shelf",
				"🔧",
				12,
				29,
				{ { "6un", "6 peças", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"hammer",
				"household",
				"shelf",
				"🔨",
				12,
				24,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"nails_screws",
				"household",
				"shelf",
				"🔩",
				24,
				6,
				{ { "nails", "pregos", 1 }, { "screws", "parafusos", 1.2 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"wall_plugs",
				"household",
				"shelf",
				"🔩",
				24,
				5,
				{ { "6mm", "6 mm", 1 }, { "8mm", "8 mm", 1.1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"measuring_tape",
				"household",
				"shelf",
				"📏",
				12,
				14,
				{ { "5m", "5 m", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"paint_roller",
				"household",
				"shelf",
				"🖌",
				12,
				16,
				{ { "23cm", "23 cm", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"paint_brush_wall",
				"household",
				"shelf",
				"🖌",
				24,
				8,
				{ { "2in", "2 pol.", 1 }, { "3in", "3 pol.", 1.3 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"sandpaper",
				"household",
				"shelf",
				"📄",
				24,
				3,
				{ { "120", "grão 120", 1 }, { "220", "grão 220", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"spray_paint",
				"household",
				"shelf",
				"🎨",
				12,
				19,
				{ { "black", "preto", 1 }, { "white", "branco", 1 }, { "red", "vermelho", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"silicone_sealant",
				"household",
				"shelf",
				"🧴",
				12,
				16,
				{ { "clear", "transparente", 1 }, { "white", "branco", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"light_bulb_warm",
				"household",
				"shelf",
				"💡",
				24,
				14,
				{ { "9w", "9 W", 1 }, { "12w", "12 W", 1.2 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"night_light",
				"household",
				"shelf",
				"💡",
				24,
				16,
				{ { "plug", "de tomada", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"smoke_detector",
				"household",
				"shelf",
				"🚨",
				12,
				59,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"padlock",
				"household",
				"shelf",
				"🔒",
				12,
				19,
				{ { "30mm", "30 mm", 1 }, { "50mm", "50 mm", 1.5 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"door_mat",
				"household",
				"shelf",
				"🚪",
				12,
				24,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"storage_box",
				"household",
				"shelf",
				"📦",
				12,
				29,
				{ { "20l", "20 L", 1 }, { "40l", "40 L", 1.6 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"shoe_rack",
				"household",
				"shelf",
				"👟",
				12,
				49,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"laundry_bag",
				"household",
				"shelf",
				"🧺",
				24,
				9,
				{ { "mesh", "tela", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"drying_rack",
				"household",
				"shelf",
				"🧺",
				12,
				59,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"bath_mat",
				"household",
				"shelf",
				"🛁",
				12,
				24,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"shower_curtain",
				"household",
				"shelf",
				"🚿",
				12,
				29,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"pillowcase",
				"household",
				"shelf",
				"🛏",
				12,
				19,
				{ { "2un", "2 un", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"bed_sheet_set",
				"household",
				"shelf",
				"🛏",
				12,
				79,
				{ { "single", "solteiro", 1 }, { "double", "casal", 1.4 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"pillow",
				"household",
				"shelf",
				"🛏",
				12,
				39,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"blanket",
				"household",
				"shelf",
				"🛏",
				12,
				69,
				{ { "single", "solteiro", 1 }, { "double", "casal", 1.4 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"face_towel",
				"household",
				"shelf",
				"🧺",
				24,
				12,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.aurel }
			),
			fam(
				"bar_soap_glycerin",
				"personal",
				"shelf",
				"🧼",
				24,
				5,
				{ { "90g", "90 g", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"liquid_soap_body",
				"personal",
				"shelf",
				"🧴",
				12,
				14,
				{ { "400ml", "400 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"kids_shampoo",
				"personal",
				"shelf",
				"👶",
				12,
				14,
				{ { "2in1", "2 em 1", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"hair_cream_combing",
				"personal",
				"shelf",
				"💇",
				12,
				12,
				{ { "300g", "300 g", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_wax",
				"personal",
				"shelf",
				"💇",
				24,
				16,
				{ { "60g", "60 g", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_mousse",
				"personal",
				"shelf",
				"💇",
				12,
				18,
				{ { "150ml", "150 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"dry_skin_oil",
				"personal",
				"shelf",
				"💧",
				12,
				24,
				{ { "100ml", "100 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"after_sun",
				"personal",
				"shelf",
				"☀",
				12,
				22,
				{ { "200ml", "200 ml", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"self_tanner",
				"personal",
				"shelf",
				"☀",
				12,
				34,
				{ { "150ml", "150 ml", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"lip_scrub",
				"personal",
				"shelf",
				"💄",
				24,
				14,
				{ { "15g", "15 g", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"acne_gel",
				"personal",
				"shelf",
				"💧",
				24,
				22,
				{ { "30g", "30 g", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"clay_mask",
				"personal",
				"shelf",
				"🧖",
				12,
				19,
				{ { "green", "argila verde", 1 }, { "white", "argila branca", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"hair_removal_cream",
				"personal",
				"shelf",
				"🧴",
				12,
				16,
				{ { "100g", "100 g", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"wax_strips",
				"personal",
				"shelf",
				"🧴",
				24,
				14,
				{ { "16un", "16 un", 1 } },
				{ B.aurel, B.brisol, B.vitalis }
			),
			fam(
				"cotton_swab_kids",
				"personal",
				"shelf",
				"👶",
				24,
				5,
				{ { "75un", "75 un", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"foot_file",
				"personal",
				"shelf",
				"🦶",
				24,
				11,
				{ { "std", "padrão", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"comb",
				"personal",
				"shelf",
				"💇",
				24,
				4,
				{ { "fine", "dentes finos", 1 }, { "wide", "dentes largos", 1 } },
				{ B.aurel, B.brisol }
			),
			fam(
				"hair_brush_round",
				"personal",
				"shelf",
				"💇",
				12,
				24,
				{ { "std", "padrão", 1 } },
				{ B.brisol, B.vitalis }
			),
			fam(
				"kids_vit_gummies",
				"pharmacy",
				"shelf",
				"🍬",
				12,
				29,
				{ { "30un", "30 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"omega3_kids",
				"pharmacy",
				"shelf",
				"💊",
				12,
				34,
				{ { "60cp", "60 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"biotin",
				"pharmacy",
				"shelf",
				"💊",
				12,
				24,
				{ { "60cp", "60 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"iron_drops",
				"pharmacy",
				"shelf",
				"💊",
				12,
				19,
				{ { "30ml", "30 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"glucosamine",
				"pharmacy",
				"shelf",
				"💊",
				12,
				49,
				{ { "60cp", "60 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"electrolyte_tabs",
				"pharmacy",
				"shelf",
				"💊",
				24,
				16,
				{ { "20un", "20 un", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"honey_lozenges",
				"pharmacy",
				"shelf",
				"🍯",
				24,
				9,
				{ { "honey", "mel e limão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"chest_rub",
				"pharmacy",
				"shelf",
				"💊",
				24,
				12,
				{ { "30g", "30 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"saline_spray_kids",
				"pharmacy",
				"shelf",
				"👶",
				24,
				14,
				{ { "50ml", "50 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"thermometer_ear",
				"pharmacy",
				"shelf",
				"🌡",
				12,
				99,
				{ { "std", "padrão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"cold_pack",
				"pharmacy",
				"shelf",
				"❄",
				12,
				19,
				{ { "std", "padrão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"insect_bite_gel",
				"pharmacy",
				"shelf",
				"🐝",
				24,
				14,
				{ { "30g", "30 g", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"prenatal_vitamins",
				"pharmacy",
				"shelf",
				"💊",
				12,
				39,
				{ { "30cp", "30 cáps.", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"contact_solution",
				"pharmacy",
				"shelf",
				"👁",
				12,
				29,
				{ { "360ml", "360 ml", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"lens_case",
				"pharmacy",
				"shelf",
				"👁",
				24,
				6,
				{ { "std", "padrão", 1 } },
				{ B.vitalis, B.farmavida }
			),
			fam(
				"reading_glasses",
				"pharmacy",
				"shelf",
				"👓",
				12,
				29,
				{ { "15", "+1,5", 1 }, { "20", "+2,0", 1 }, { "25", "+2,5", 1 } },
				{ B.vitalis }
			),
			fam(
				"dog_shampoo_puppy",
				"pet",
				"shelf",
				"🐶",
				12,
				16,
				{ { "500ml", "500 ml", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"dog_treat_jerky",
				"pet",
				"shelf",
				"🐶",
				24,
				14,
				{ { "100g", "100 g", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"cat_treat_cream",
				"pet",
				"shelf",
				"🐱",
				24,
				9,
				{ { "4un", "4 sachês", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"cat_dry_kitten",
				"pet",
				"shelf",
				"🐱",
				12,
				24,
				{ { "1kg", "1 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"dog_dry_small",
				"pet",
				"shelf",
				"🐶",
				12,
				22,
				{ { "1kg", "1 kg", 1 }, { "3kg", "3 kg", 2.7 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_odor_spray",
				"pet",
				"shelf",
				"🐾",
				12,
				16,
				{ { "500ml", "500 ml", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"pet_gate",
				"pet",
				"shelf",
				"🐾",
				12,
				89,
				{ { "std", "padrão", 1 } },
				{ B.petuxa }
			),
			fam(
				"pet_travel_bowl",
				"pet",
				"shelf",
				"🐾",
				24,
				12,
				{ { "silicone", "silicone", 1 } },
				{ B.petuxa }
			),
			fam(
				"pet_blanket",
				"pet",
				"shelf",
				"🐾",
				12,
				24,
				{ { "std", "padrão", 1 } },
				{ B.petuxa }
			),
			fam(
				"hamster_bedding",
				"pet",
				"shelf",
				"🐹",
				12,
				14,
				{ { "1kg", "1 kg", 1 } },
				{ B.petuxa, B.quintal }
			),
			fam(
				"school_backpack_kids",
				"stationery",
				"shelf",
				"🎒",
				6,
				89,
				{ { "std", "padrão", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"lunch_bag",
				"stationery",
				"shelf",
				"🍱",
				12,
				39,
				{ { "thermal", "térmica", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"pencil_box_set",
				"stationery",
				"shelf",
				"✏",
				12,
				24,
				{ { "12col", "12 cores", 1 }, { "24col", "24 cores", 1.7 } },
				{ B.escriba, B.traco }
			),
			fam(
				"tempera_paint",
				"stationery",
				"shelf",
				"🎨",
				12,
				12,
				{ { "6col", "6 cores", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"school_glue_big",
				"stationery",
				"shelf",
				"💧",
				24,
				6,
				{ { "90g", "90 g", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"notebook_10sub",
				"stationery",
				"shelf",
				"📓",
				12,
				24,
				{ { "200f", "200 folhas", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"drawing_notebook",
				"stationery",
				"shelf",
				"📓",
				24,
				9,
				{ { "48f", "48 folhas", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"book_cover",
				"stationery",
				"shelf",
				"📘",
				24,
				5,
				{ { "roll", "rolo", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"name_labels",
				"stationery",
				"shelf",
				"🏷",
				24,
				6,
				{ { "30un", "30 un", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"pencil_eraser_combo",
				"stationery",
				"shelf",
				"✏",
				24,
				4,
				{ { "kit", "kit", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"sci_calculator",
				"stationery",
				"shelf",
				"🔢",
				12,
				69,
				{ { "std", "padrão", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"usb_drive",
				"stationery",
				"shelf",
				"💾",
				12,
				34,
				{ { "32gb", "32 GB", 1 }, { "64gb", "64 GB", 1.4 } },
				{ B.escriba, B.traco }
			),
			fam(
				"mouse_pad",
				"stationery",
				"shelf",
				"🖱",
				24,
				12,
				{ { "std", "padrão", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"headset_office",
				"stationery",
				"shelf",
				"🎧",
				12,
				59,
				{ { "usb", "USB", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"wall_calendar",
				"stationery",
				"shelf",
				"📅",
				24,
				12,
				{ { "2027", "2027", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"greeting_cards",
				"stationery",
				"shelf",
				"💌",
				24,
				6,
				{ { "birthday", "aniversário", 1 }, { "thanks", "agradecimento", 1 } },
				{ B.escriba, B.traco }
			),
			fam(
				"sport_bottle",
				"toys",
				"shelf",
				"💧",
				12,
				24,
				{ { "750ml", "750 ml", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"yoga_mat",
				"toys",
				"shelf",
				"🧘",
				12,
				59,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"dumbbell_pair",
				"toys",
				"shelf",
				"🏋",
				6,
				49,
				{ { "1kg", "1 kg", 1 }, { "2kg", "2 kg", 1.7 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"resistance_band",
				"toys",
				"shelf",
				"💪",
				24,
				19,
				{ { "light", "leve", 1 }, { "medium", "média", 1 }, { "strong", "forte", 1.1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"hula_hoop",
				"toys",
				"shelf",
				"⭕",
				12,
				16,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"beach_ball",
				"toys",
				"shelf",
				"🏐",
				24,
				9,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"beach_bucket_set",
				"toys",
				"shelf",
				"🏖",
				12,
				19,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"camping_lantern",
				"toys",
				"shelf",
				"🏕",
				12,
				39,
				{ { "led", "LED", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"cooler_bag",
				"toys",
				"shelf",
				"❄",
				12,
				49,
				{ { "12l", "12 L", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"fishing_kit",
				"toys",
				"shelf",
				"🎣",
				12,
				49,
				{ { "kids", "infantil", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"model_car",
				"toys",
				"shelf",
				"🚗",
				12,
				39,
				{ { "1_24", "escala 1:24", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"collectible_cards",
				"toys",
				"shelf",
				"🃏",
				24,
				9,
				{ { "pack", "pacote", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"sticker_album",
				"toys",
				"shelf",
				"📒",
				24,
				12,
				{ { "std", "padrão", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"party_favors",
				"toys",
				"shelf",
				"🎉",
				24,
				9,
				{ { "10un", "10 un", 1 } },
				{ B.brincalar, B.ludo }
			),
			fam(
				"confetti",
				"toys",
				"shelf",
				"🎊",
				24,
				4,
				{ { "50g", "50 g", 1 } },
				{ B.brincalar, B.ludo }
			),
		},
	},
} :: { Lot })

local function round(x: number): number
	return math.floor(x + 0.5)
end

-- Todos os SKUs dos lotes, prontos para Products.LIST.
function ProductLots.expand(): { any }
	local out = {}
	for _, lot in ProductLots.LOTS do
		for _, f in lot.families do
			for _, size in f.sizes do
				for _, brand in f.brands do
					local units = size.units or f.units
					local price = math.max(2, round(f.base * size.mult * brand.factor))
					table.insert(out, {
						id = `{f.family}_{size.key}_{brand.key}`,
						category = f.category,
						icon = f.icon,
						unitsPerBox = units,
						boxCost = math.max(1, round(price * units * (1 - ProductLots.MARGIN))),
						refPrice = price,
						display = f.display,
						perishMinutes = f.perishMinutes,
						unlockLevel = f.unlockLevel or 1,
						segment = f.segment,
						lot = lot.id,
						family = f.family,
						brand = brand.label,
						size = size.label,
					})
				end
			end
		end
	end
	return out
end

-- Nome de cada SKU num idioma: família traduzida + marca + tamanho.
-- sizeNames: tradução opcional dos rótulos de tamanho (Config/SizeLabels no inglês).
function ProductLots.names(
	families: { [string]: string },
	sizeNames: { [string]: string }?
): { [string]: string }
	local out = {}
	for _, p in ProductLots.expand() do
		local f = families[`family.{p.family}`]
		if f then
			local size = if sizeNames then sizeNames[p.size] or p.size else p.size
			out[`product.{p.id}`] = `{f} {p.brand} {size}`
		end
	end
	return out
end

-- Validador de lote: devolve a lista de problemas (vazia = lote aprovado).
function ProductLots.validate(
	products: { any },
	cfg: {
		categories: { string },
		displays: { [string]: boolean },
		segments: { [string]: string },
	}
): { string }
	local problems = {}
	local seen: { [string]: boolean } = {}
	for _, p in products do
		local id = p.id
		if type(id) ~= "string" or not string.match(id, "^[%w_]+$") or #id > 32 then
			table.insert(problems, `id inválido: {tostring(id)}`)
			continue
		end
		if seen[id] then
			table.insert(problems, `id repetido: {id}`)
		end
		seen[id] = true
		if not table.find(cfg.categories, p.category) then
			table.insert(problems, `{id}: categoria {tostring(p.category)}`)
		end
		if not cfg.displays[p.display] then
			table.insert(problems, `{id}: expositor {tostring(p.display)}`)
		end
		if p.segment ~= nil and cfg.segments[p.segment] == nil then
			table.insert(problems, `{id}: segmento {tostring(p.segment)}`)
		end
		local u, c, r = p.unitsPerBox, p.boxCost, p.refPrice
		if type(u) ~= "number" or u < 1 or u > 48 or u % 1 ~= 0 then
			table.insert(problems, `{id}: unidades por caixa`)
		elseif
			type(c) ~= "number"
			or c < 1
			or c % 1 ~= 0
			or type(r) ~= "number"
			or r < 1
			or r % 1 ~= 0
		then
			table.insert(problems, `{id}: preço`)
		else
			local revenue = r * u
			local margin = (revenue - c) / revenue
			if margin < 0.2 or margin > 0.45 then
				table.insert(problems, `{id}: margem {margin}`)
			end
		end
		if type(p.icon) ~= "string" or p.icon == "" then
			table.insert(problems, `{id}: ícone`)
		end
	end
	return problems
end

return table.freeze(ProductLots)
