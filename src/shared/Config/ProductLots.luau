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
				icon = "🫘",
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
				icon = "🫒",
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
				"🗑️",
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
				"🪥",
				24,
				6,
				{ { "90g", "90 g", 1 } },
				{ B.aurel, B.brisol, B.lumare }
			),
			fam(
				"toothbrush",
				"personal",
				"shelf",
				"🪥",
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
function ProductLots.names(families: { [string]: string }): { [string]: string }
	local out = {}
	for _, p in ProductLots.expand() do
		local f = families[`family.{p.family}`]
		if f then
			out[`product.{p.id}`] = `{f} {p.brand} {p.size}`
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
