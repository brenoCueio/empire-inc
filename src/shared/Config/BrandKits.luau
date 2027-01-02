--!strict
--[[
	BrandKits: equipamentos e decoração com identidade de marca (docs/BRANDS.md),
	no mesmo formato do SegmentKits. Hoje: Big Açaí.

	Peça com `brand` é um ponto de aplicação da marca: o BrandController desenha
	nela o logotipo liberado no lugar onde o jogo roda. `mark` diz o que vai ali
	("logo", "menu" ou "order") e `both` repete no verso. As cores das peças saem
	do registro (Config/Brands). Frente = +Z. Módulo PURO.
]]

local function need(name: string): any
	return if script ~= nil
		then (require :: any)((script.Parent :: any)[name])
		else (require :: any)(`./{name}`)
end
local SegmentKits = need("SegmentKits")
local Brands = need("Brands")
local Dimensions = need("Dimensions")

type Rgb = { number }
type Piece = any
export type Kit = any

local B = Brands.LIST.bigacai
local PURPLE: Rgb = B.main
local YELLOW: Rgb = B.accent
local PAPER: Rgb = B.paper
local DEEP: Rgb = { 92, 30, 78 }
local DARK: Rgb = { 36, 38, 44 }
local STEEL: Rgb = { 196, 201, 208 }
local WOOD: Rgb = { 176, 124, 78 }

local function box(n: string, s: { number }, p: { number }, c: Rgb?, m: string?): Piece
	return { n = n, k = "box", s = s, p = p, c = c, m = m or "SmoothPlastic" }
end
local function cyl(n: string, w: number, h: number, p: { number }, c: Rgb?, m: string?): Piece
	return { n = n, k = "cyl", s = { w, h, w }, p = p, c = c, m = m or "SmoothPlastic" }
end
local function glow(p: Piece): Piece
	p.m, p.glow = "Neon", true
	return p
end
-- Ponto de aplicação da marca.
local function branded(p: Piece, mark: string?, both: boolean?): Piece
	p.brand, p.mark, p.both = B.id, mark or "logo", both
	return p
end

local LIST: { Kit } = {}
local EDGE = Dimensions.WALL_THICKNESS
local function add(
	id: string,
	category: string,
	size: { number },
	price: number,
	tags: any,
	pieces: { Piece }
)
	table.insert(LIST, {
		id = id,
		category = category,
		layer = if category == "walls" then "edge" else "object",
		w = size[1],
		d = size[2],
		h = size[3],
		price = price,
		color = PURPLE,
		material = "SmoothPlastic",
		tags = tags,
		pieces = pieces,
	})
end

-- Cubas, complementos e copos sobre o tampo (altura `y`).
local function counterTop(out: { Piece }, y: number, x: number)
	table.insert(out, box("TubAcai", { 1.5, 0.3, 1 }, { x - 1.6, y + 0.12, -0.5 }, { 64, 18, 70 }))
	table.insert(
		out,
		box("TubCream", { 1.5, 0.3, 1 }, { x + 0.1, y + 0.12, -0.5 }, { 248, 244, 232 })
	)
	local tones = { { 196, 150, 82 }, { 246, 220, 96 }, { 220, 40, 54 }, { 92, 52, 30 } }
	for i, c in tones do
		table.insert(out, cyl(`Topping{i}`, 0.5, 0.32, { x - 2.4 + i * 0.65, y + 0.14, 0.55 }, c))
	end
	table.insert(out, cyl("Cups", 0.5, 1.1, { x + 2.3, y + 0.55, -0.6 }, PAPER))
	table.insert(out, cyl("CupsB", 0.6, 0.8, { x + 3, y + 0.4, -0.6 }, PAPER))
	-- Embalagens: porta-guardanapos e pilha de tampas.
	table.insert(out, box("NapkinBox", { 0.7, 0.5, 0.6 }, { x - 3.1, y + 0.25, -0.6 }, PURPLE))
	table.insert(out, box("Napkins", { 0.5, 0.2, 0.45 }, { x - 3.1, y + 0.55, -0.6 }, PAPER))
	table.insert(out, cyl("Lids", 0.55, 0.45, { x + 2.6, y + 0.22, 0.45 }, PAPER))
end

-- Balcão de montagem: mesma função, tamanho e preço da estação de açaí.
do
	local pieces = {
		box("Body", { 7.6, 3, 2.6 }, { 0, 1.7, 0 }, PURPLE),
		box("Kick", { 7.2, 0.2, 2.3 }, { 0, 0.1, 0 }, DARK),
		box("Stripe", { 7.7, 0.18, 2.7 }, { 0, 3.05, 0 }, YELLOW),
		box("Top", { 8, 0.2, 3.1 }, { 0, 3.35, 0 }, PAPER, "Marble"),
		branded(box("FrontLogo", { 2.5, 2.4, 0.08 }, { 0, 1.65, 1.36 }, PAPER)),
		box("PostL", { 0.2, 2.8, 0.2 }, { -3.4, 4.8, -1.3 }, DEEP),
		box("PostR", { 0.2, 2.8, 0.2 }, { 3.4, 4.8, -1.3 }, DEEP),
		branded(box("MenuBoard", { 6.4, 1.7, 0.16 }, { 0, 5.9, -1.3 }, DEEP), "menu"),
	}
	counterTop(pieces, 3.45, 0)
	add("bigacai_station", "store", { 2, 1, 4.2 }, 1_600, {
		at = { "functional.production.food" },
		seg = { "icecream" },
		words = "acai balcao big acai complementos montagem marca franquia brand counter",
		family = "acai_station",
	}, pieces)
end

-- Quiosque: balcão em L com cobertura, letreiro dos quatro lados e cardápio.
do
	local pieces = {
		box("Floor", { 11.8, 0.1, 7.8 }, { 0, 0.05, 0 }, { 232, 226, 232 }, "Slate"),
		box("Body", { 10.6, 3, 2 }, { 0, 1.6, 2.4 }, PURPLE),
		box("Stripe", { 10.7, 0.18, 2.1 }, { 0, 2.95, 2.4 }, YELLOW),
		box("Top", { 11, 0.2, 2.6 }, { 0, 3.25, 2.4 }, PAPER, "Marble"),
		branded(box("FrontLogo", { 2.4, 2.4, 0.08 }, { 0, 1.6, 3.46 }, PAPER)),
		box("SideL", { 0.5, 3, 4.4 }, { -5.3, 1.6, -0.8 }, PURPLE),
		-- A lateral direita (+x) fica aberta: é por onde o atendente entra.
		box("Back", { 7, 5.6, 0.3 }, { 0, 2.9, -3.5 }, DEEP),
		box("Fridge", { 2.4, 5, 1.2 }, { -2, 2.6, -2.7 }, STEEL, "Metal"),
		branded(box("FridgeLogo", { 1.8, 1.8, 0.06 }, { -2, 3.4, -2.06 }, PAPER)),
		branded(box("MenuBoard", { 4.4, 2, 0.12 }, { 1.4, 4.4, -3.28 }, DEEP), "menu"),
		box("Roof", { 11.8, 0.4, 7.8 }, { 0, 7.6, 0 }, PURPLE),
		box("RoofEdge", { 11.9, 0.2, 7.9 }, { 0, 7.3, 0 }, YELLOW),
		branded(box("RoofSign", { 5, 2.4, 0.4 }, { 0, 9, 3.3 }, PAPER), "logo", true),
		glow(box("SignLight", { 5, 0.12, 0.3 }, { 0, 7.86, 3.3 }, YELLOW)),
	}
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			table.insert(
				pieces,
				box(`Post{sx}{sz}`, { 0.35, 7.2, 0.35 }, { sx * 5.5, 3.7, sz * 3.5 }, PAPER)
			)
		end
	end
	local lamp = glow(box("Lamp", { 8, 0.1, 0.4 }, { 0, 7.15, 1 }, { 255, 244, 224 }))
	lamp.light = 14
	table.insert(pieces, lamp)
	-- As peças do tampo ficam em z de -0,5 a 0,55: descem para o balcão.
	table.insert(pieces, box("PartyBox", { 1.7, 1, 1.3 }, { -3.7, 3.85, 2.2 }, PURPLE, "Cardboard"))
	table.insert(pieces, box("PartyLid", { 1.8, 0.14, 1.4 }, { -3.7, 4.38, 2.2 }, YELLOW))
	table.insert(pieces, branded(box("PartyLogo", { 0.8, 0.8, 0.05 }, { -3.7, 3.85, 2.88 }, PAPER)))
	local top: { Piece } = {}
	counterTop(top, 3.35, 2.1)
	for _, p in top do
		p.p[3] += 2.3
		table.insert(pieces, p)
	end
	add("bigacai_kiosk", "store", { 3, 2, 10.2 }, 3_600, {
		at = { "functional.production.food", "functional.food.stalls" },
		seg = { "icecream", "mall" },
		words = "quiosque acai big acai marca franquia kiosk stand shopping",
	}, pieces)
end

-- Freezer vertical adesivado: o modelo do freezer comum com a cor da marca.
do
	local base = SegmentKits.get("freezer_upright")
	local pieces: { Piece } = {}
	for _, p in base.pieces do
		local copy = table.clone(p)
		if p.n == "Top" then
			copy.c = PURPLE
		end
		table.insert(pieces, copy)
	end
	table.insert(pieces, branded(box("TopLogo", { 2, 0.76, 0.06 }, { 0, 6.1, 1.7 }, PAPER)))
	add("bigacai_freezer", "store", { 2, 1, 6.5 }, base.price, {
		at = { "functional.cooling.all", "functional.displays.food" },
		seg = { "icecream", "supermarket" },
		words = "freezer adesivado big acai marca geladeira congelados branded freezer",
		family = "freezer_upright",
	}, pieces)
	LIST[#LIST].color = base.color
end

-- Mesa com quatro banquetas (lugares de verdade, como a mesa comum).
do
	local pieces = {
		cyl("Foot", 2, 0.15, { 0, 0.08, 0 }, DEEP),
		cyl("Stem", 0.35, 2.5, { 0, 1.35, 0 }, DEEP),
		cyl("TableTop", 4, 0.2, { 0, 2.7, 0 }, PAPER),
		cyl("Rim", 4.1, 0.1, { 0, 2.6, 0 }, YELLOW),
	}
	for i = 0, 3 do
		local a = math.pi / 4 + i * math.pi / 2
		local x, z = math.cos(a) * 3, math.sin(a) * 3
		table.insert(pieces, cyl(`Seat{i}`, 1.3, 0.25, { x, 1.6, z }, PURPLE))
		table.insert(pieces, cyl(`SeatLeg{i}`, 0.3, 1.45, { x, 0.75, z }, STEEL, "Metal"))
	end
	add("bigacai_table", "furniture", { 2, 2, 2.8 }, 220, {
		at = { "furniture.tables.dining" },
		seg = { "icecream", "restaurant" },
		words = "mesa cadeiras banquetas acai big acai marca table stools",
	}, pieces)
end

-- Mesa com guarda-sol (área externa).
do
	local pieces = {
		cyl("Foot", 2, 0.2, { 0, 0.1, 0 }, DEEP),
		cyl("Pole", 0.22, 8, { 0, 4.1, 0 }, PAPER),
		cyl("TableTop", 3.4, 0.2, { 0, 2.6, 0 }, PAPER),
		cyl("Canopy", 7.6, 0.25, { 0, 7.4, 0 }, PURPLE, "Fabric"),
		cyl("CanopyB", 5.4, 0.3, { 0, 7.65, 0 }, YELLOW, "Fabric"),
		cyl("CanopyC", 3.2, 0.35, { 0, 7.95, 0 }, PURPLE, "Fabric"),
		branded(box("Flap", { 1.7, 1, 0.08 }, { 0, 6.9, 3.76 }, PAPER), "logo", true),
	}
	for _, sx in { -1, 1 } do
		table.insert(pieces, box(`Chair{sx}`, { 1.4, 0.2, 1.4 }, { sx * 2.7, 1.5, 0 }, PURPLE))
		table.insert(pieces, box(`ChairBack{sx}`, { 0.2, 1.6, 1.4 }, { sx * 3.4, 2.3, 0 }, PURPLE))
		table.insert(pieces, cyl(`ChairLeg{sx}`, 0.3, 1.4, { sx * 2.7, 0.7, 0 }, STEEL, "Metal"))
	end
	add("bigacai_parasol", "furniture", { 2, 2, 8.2 }, 420, {
		at = { "furniture.tables.outdoor" },
		seg = { "icecream", "outdoor" },
		words = "guarda sol ombrelone mesa acai big acai marca parasol umbrella",
	}, pieces)
end

-- Letreiro luminoso para a fachada.
add("bigacai_sign", "decor", { 3, 1, 11 }, 900, {
	at = { "signs.store.all" },
	seg = { "icecream", "mall" },
	words = "letreiro fachada luminoso placa acai big acai marca sign facade",
	family = "store_sign_market",
}, {
	box("PostL", { 0.4, 7.4, 0.4 }, { -5.2, 3.7, 0 }, DEEP, "Metal"),
	box("PostR", { 0.4, 7.4, 0.4 }, { 5.2, 3.7, 0 }, DEEP, "Metal"),
	box("Panel", { 11.6, 3.4, 0.7 }, { 0, 9, 0 }, PURPLE),
	glow(box("EdgeTop", { 11.8, 0.16, 0.8 }, { 0, 10.75, 0 }, YELLOW)),
	glow(box("EdgeBottom", { 11.8, 0.16, 0.8 }, { 0, 7.25, 0 }, YELLOW)),
	branded(box("PanelLogo", { 4, 3.2, 0.1 }, { 0, 9, 0.42 }, PAPER)),
})

-- Totem externo de duas faces.
add("bigacai_totem", "decor", { 1, 1, 11 }, 1_400, {
	at = { "signs.brand.all" },
	seg = { "icecream", "outdoor" },
	words = "totem externo placa acai big acai marca pylon sign",
}, {
	box("Base", { 3.4, 0.5, 2 }, { 0, 0.25, 0 }, DARK, "Concrete"),
	box("Body", { 3, 10, 0.9 }, { 0, 5.5, 0 }, PURPLE),
	glow(box("EdgeL", { 0.14, 10, 1 }, { -1.55, 5.5, 0 }, YELLOW)),
	glow(box("EdgeR", { 0.14, 10, 1 }, { 1.55, 5.5, 0 }, YELLOW)),
	branded(box("Logo", { 2.8, 2.8, 1 }, { 0, 8.6, 0 }, PAPER), "logo", true),
	branded(box("Menu", { 2.7, 4.6, 1 }, { 0, 4.2, 0 }, DEEP), "menu", true),
})

-- Cardápio digital de pé.
add("bigacai_menu", "decor", { 1, 1, 6.6 }, 680, {
	at = { "signs.menus.all", "signs.screens.all" },
	seg = { "icecream" },
	words = "cardapio digital tela precos acai big acai marca menu board screen",
}, {
	box("Base", { 2.6, 0.2, 1.6 }, { 0, 0.1, 0 }, DARK, "Metal"),
	box("Stem", { 0.4, 1.4, 0.3 }, { 0, 0.9, 0 }, DARK, "Metal"),
	box("Case", { 3.2, 4.8, 0.3 }, { 0, 4, 0 }, DARK, "Metal"),
	branded(box("Screen", { 3, 4.6, 0.06 }, { 0, 4, 0.18 }, DEEP), "menu"),
})

-- Banner promocional.
add("bigacai_banner", "decor", { 1, 1, 7.4 }, 260, {
	at = { "signs.brand.all" },
	seg = { "icecream" },
	words = "banner promocional faixa acai big acai marca roll up",
}, {
	box("Base", { 3, 0.25, 1.2 }, { 0, 0.13, 0 }, STEEL, "Metal"),
	box("Cloth", { 2.8, 6.8, 0.08 }, { 0, 3.7, 0 }, PURPLE, "Fabric"),
	box("Band", { 2.82, 0.3, 0.1 }, { 0, 3.4, 0 }, YELLOW, "Fabric"),
	branded(box("Logo", { 2.5, 2.5, 0.12 }, { 0, 5.4, 0 }, PAPER), "logo", true),
	cyl("CupArt", 1.1, 1.7, { 0, 1.75, 0 }, PAPER),
	cyl("CupArtBand", 1.14, 0.4, { 0, 1.3, 0 }, PURPLE),
	cyl("CupArtTop", 1, 0.3, { 0, 2.7, 0 }, { 64, 18, 70 }),
})

-- Painel decorativo para o salão.
add("bigacai_panel", "decor", { 2, 1, 8 }, 540, {
	at = { "decor.wall.art" },
	seg = { "icecream" },
	words = "painel decorativo parede papel de parede acai big acai marca wall panel",
}, {
	box("Back", { 7.8, 7.8, 0.3 }, { 0, 3.95, -1.6 }, DEEP),
	box("Wood", { 7.8, 2, 0.4 }, { 0, 1, -1.55 }, WOOD, "WoodPlanks"),
	box("LeafA", { 1.9, 0.5, 0.1 }, { -2.7, 6.6, -1.4 }, { 140, 190, 70 }),
	box("LeafB", { 1.9, 0.5, 0.1 }, { 2.7, 3, -1.4 }, { 140, 190, 70 }),
	box("DotA", { 0.8, 0.8, 0.1 }, { 2.9, 6.7, -1.4 }, YELLOW),
	box("DotB", { 0.8, 0.8, 0.1 }, { -2.9, 2.9, -1.4 }, YELLOW),
	branded(box("Logo", { 3.8, 3.8, 0.12 }, { 0, 4.9, -1.38 }, PAPER)),
})

-- Placa de atendimento ("Peça aqui" / "Retire aqui").
add("bigacai_order_sign", "decor", { 1, 1, 7 }, 180, {
	at = { "signs.guide.all" },
	seg = { "icecream" },
	words = "placa atendimento peca aqui pedido acai big acai marca order here sign",
}, {
	cyl("Base", 1.6, 0.2, { 0, 0.1, 0 }, DARK, "Metal"),
	cyl("Pole", 0.2, 5, { 0, 2.6, 0 }, STEEL, "Metal"),
	branded(box("Plate", { 2.6, 1.5, 0.2 }, { 0, 5.8, 0 }, PURPLE), "order", true),
	box("Edge", { 2.8, 0.14, 0.26 }, { 0, 5, 0 }, YELLOW),
})

-- Copo gigante para foto e fachada.
add("bigacai_giant_cup", "decor", { 1, 1, 8 }, 900, {
	at = { "decor.monuments.giants" },
	seg = { "icecream", "outdoor" },
	words = "copo gigante escultura acai big acai marca giant cup",
}, {
	cyl("Base", 3.4, 0.3, { 0, 0.15, 0 }, DARK),
	cyl("Cup", 2.9, 5, { 0, 2.8, 0 }, PAPER),
	cyl("Band", 3, 0.8, { 0, 0.9, 0 }, PURPLE),
	branded(box("Logo", { 2.3, 2.6, 0.1 }, { 0, 3.4, 1.5 }, PAPER)),
	cyl("Acai", 2.7, 0.5, { 0, 5.5, 0 }, { 64, 18, 70 }),
	cyl("Cream", 1.9, 0.4, { 0, 5.9, 0 }, { 248, 244, 232 }),
	box("Banana", { 0.9, 0.5, 0.9 }, { -0.6, 6.2, 0.5 }, { 246, 220, 96 }),
	box("Berry", { 0.8, 0.8, 0.8 }, { 0.6, 6.3, 0.4 }, { 220, 40, 54 }),
	box("Spoon", { 0.3, 2.4, 0.2 }, { 0.9, 6.7, -0.6 }, YELLOW),
})

-- Parede com o papel da marca dos dois lados. A parede fica na borda de trás
-- do bloco e passa meia espessura de cada ponta, como as outras.
local function wall(w: number): { Piece }
	local W, z = w * 4, -2
	local out = {
		box("Wall", { W + EDGE, 12, EDGE }, { 0, 6, z }, PAPER),
		box("Skirt", { W, 2.6, EDGE + 0.1 }, { 0, 1.3, z }, PURPLE),
		box("Line", { W, 0.2, EDGE + 0.14 }, { 0, 2.7, z }, YELLOW),
		box("Crown", { W, 1, EDGE + 0.1 }, { 0, 11.46, z }, PURPLE),
	}
	for i = 0, w - 1 do
		local x = -W / 2 + 2 + i * 4
		table.insert(
			out,
			box(`Stripe{i}`, { 0.9, 8.2, EDGE + 0.06 }, { x - 1, 6.9, z }, { 246, 232, 244 })
		)
		table.insert(
			out,
			box(
				`Leaf{i}`,
				{ 0.9, 0.4, EDGE + 0.1 },
				{ x + 1, 5 + (i % 2) * 3, z },
				{ 140, 190, 70 }
			)
		)
	end
	return out
end
add("bigacai_wall", "walls", { 1, 1, 12 }, 160, {
	at = { "structure.walls.finished" },
	seg = { "icecream" },
	words = "parede papel de parede acai big acai marca wallpaper wall",
}, wall(1))

-- Fachada: três blocos de parede com letreiro e faixa de luz nas duas faces.
do
	local pieces = wall(3)
	table.insert(pieces, box("Fascia", { 11.6, 4, EDGE + 0.3 }, { 0, 8.8, -2 }, PURPLE))
	table.insert(pieces, glow(box("GlowTop", { 11.6, 0.14, EDGE + 0.4 }, { 0, 10.85, -2 }, YELLOW)))
	table.insert(pieces, glow(box("GlowLow", { 11.6, 0.14, EDGE + 0.4 }, { 0, 6.75, -2 }, YELLOW)))
	table.insert(
		pieces,
		branded(box("FasciaLogo", { 3.6, 3.6, EDGE + 0.5 }, { 0, 8.8, -2 }, PAPER), "logo", true)
	)
	add("bigacai_facade", "walls", { 3, 1, 12 }, 1_250, {
		at = { "structure.walls.finished", "signs.brand.all" },
		seg = { "icecream", "mall" },
		words = "fachada parede letreiro acai big acai marca storefront facade",
	}, pieces)
end

-- Veículos estacionados da marca (decoração; frente = +Z).
local function wheel(n: string, d: number, x: number, z: number, w: number): Piece
	local p = cyl(n, d, w, { x, d / 2, z }, { 26, 26, 30 }, "SmoothPlastic")
	p.r = { 0, 0, math.pi / 2 }
	return p
end
-- Logotipo na lateral: a placa gira para a marca olhar para os dois lados.
local function side(n: string, size: number, wide: number, p: { number }): Piece
	local plate = branded(box(n, { size, size, wide }, p, PAPER), "logo", true)
	plate.r = { 0, math.pi / 2, 0 }
	return plate
end

add("bigacai_moto", "decor", { 1, 2, 4.9 }, 2_100, {
	at = { "vehicles.parked.all" },
	seg = { "icecream", "outdoor" },
	words = "moto motocicleta delivery entrega bau mochila termica acai big acai marca motorcycle",
}, {
	wheel("WheelF", 2.1, 0, 2.3, 0.45),
	wheel("WheelB", 2.1, 0, -2.1, 0.45),
	box("Frame", { 0.7, 0.9, 3 }, { 0, 1.7, 0.1 }, DARK, "Metal"),
	box("Tank", { 1, 0.9, 1.4 }, { 0, 2.5, 0.7 }, PURPLE),
	box("TankLine", { 1.04, 0.16, 1.42 }, { 0, 2.5, 0.7 }, YELLOW),
	box("Seat", { 0.9, 0.3, 1.6 }, { 0, 2.65, -0.7 }, DARK, "Fabric"),
	box("Fork", { 0.5, 2, 0.3 }, { 0, 2.3, 2 }, STEEL, "Metal"),
	box("Bars", { 2, 0.15, 0.15 }, { 0, 3.5, 1.8 }, DARK, "Metal"),
	glow(box("Lamp", { 0.5, 0.5, 0.2 }, { 0, 3, 2.25 }, { 255, 250, 220 })),
	box("Bag", { 1.9, 1.9, 1.7 }, { 0, 3.85, -2.1 }, PURPLE, "Fabric"),
	box("BagTop", { 1.94, 0.14, 1.74 }, { 0, 4.8, -2.1 }, YELLOW, "Fabric"),
	side("BagLogo", 1.4, 1.98, { 0, 3.8, -2.1 }),
	branded(box("BagBack", { 1.4, 1.4, 1.78 }, { 0, 3.8, -2.1 }, PAPER), "logo", true),
})

add("bigacai_backpack", "decor", { 1, 1, 5 }, 240, {
	at = { "signs.brand.all" },
	seg = { "icecream" },
	words = "mochila termica entregador delivery suporte acai big acai marca thermal bag",
}, {
	cyl("Base", 2, 0.2, { 0, 0.1, 0 }, DARK, "Metal"),
	cyl("Pole", 0.25, 2.4, { 0, 1.3, 0 }, STEEL, "Metal"),
	box("Bag", { 2.3, 2.4, 1.8 }, { 0, 3.6, 0 }, PURPLE, "Fabric"),
	box("Top", { 2.34, 0.16, 1.84 }, { 0, 4.85, 0 }, YELLOW, "Fabric"),
	box("StrapL", { 0.25, 2, 0.1 }, { -0.6, 3.6, -0.95 }, DARK, "Fabric"),
	box("StrapR", { 0.25, 2, 0.1 }, { 0.6, 3.6, -0.95 }, DARK, "Fabric"),
	branded(box("Logo", { 1.7, 1.7, 0.06 }, { 0, 3.6, 0.93 }, PAPER)),
})

-- Furgão e caminhão: cabine, baú com a marca dos lados e atrás.
local function hauler(w: number, l: number, h: number, cold: boolean): { Piece }
	local front = l / 2
	local cab = l * 0.28
	local boxL = l - cab - 0.3
	local boxZ = -front + boxL / 2 + 0.1
	local boxH = h - 1.7
	local logo = math.min(boxH - 1, 4.4)
	local out = {
		box("Chassis", { w - 0.6, 0.6, l - 0.6 }, { 0, 1.5, 0 }, DARK, "Metal"),
		box("Cab", { w - 0.2, h * 0.5, cab }, { 0, 1.5 + h * 0.25, front - cab / 2 - 0.1 }, PURPLE),
		box(
			"Glass",
			{ w - 0.1, h * 0.2, cab * 0.5 },
			{ 0, 1.5 + h * 0.37, front - cab * 0.25 - 0.02 },
			{ 60, 84, 104 }
		),
		box("Bumper", { w - 0.2, 0.6, 0.3 }, { 0, 1.5, front - 0.16 }, DARK),
		box("Box", { w - 0.2, boxH, boxL }, { 0, 1.6 + boxH / 2, boxZ }, PAPER),
		box("BoxBand", { w - 0.14, 0.5, boxL + 0.04 }, { 0, 2.2, boxZ }, PURPLE),
		box("BoxLine", { w - 0.12, 0.16, boxL + 0.05 }, { 0, 2.55, boxZ }, YELLOW),
		side("SideLogo", logo, w - 0.08, { 0, 1.9 + boxH / 2, boxZ }),
	}
	-- A marca sai na face +Z: a placa de trás gira meia volta.
	local back = branded(
		box(
			"BackLogo",
			{ logo * 0.7, logo * 0.7, 0.08 },
			{ 0, 1.9 + boxH / 2, -front + 0.06 },
			PAPER
		)
	)
	back.r = { 0, math.pi, 0 }
	table.insert(out, back)
	for _, sx in { -1, 1 } do
		table.insert(
			out,
			glow(
				box(
					`Light{sx}`,
					{ 0.9, 0.5, 0.1 },
					{ sx * (w / 2 - 0.8), 2.2, front - 0.06 },
					{ 255, 250, 220 }
				)
			)
		)
		for i, z in { front - cab * 0.6, -front + l * 0.2 } do
			table.insert(out, wheel(`Wheel{i}{sx}`, 2.5, sx * (w / 2 - 0.55), z, 0.9))
		end
	end
	if cold then
		table.insert(
			out,
			box("Cooler", { w * 0.6, 1.3, 1 }, { 0, h - 0.9, front - cab + 0.35 }, STEEL, "Metal")
		)
	end
	return out
end
add("bigacai_van", "decor", { 2, 4, 7.6 }, 5_200, {
	at = { "vehicles.parked.all" },
	seg = { "icecream", "outdoor" },
	words = "van furgao abastecimento entrega acai big acai marca delivery van",
}, hauler(6.6, 15.4, 7.6, false))
add("bigacai_truck", "decor", { 2, 5, 9.4 }, 8_400, {
	at = { "vehicles.parked.all" },
	seg = { "icecream", "outdoor" },
	words = "caminhao refrigerado frio bau entrega acai big acai marca refrigerated truck",
}, hauler(7.6, 19.6, 9.4, true))

local BrandKits = { LIST = LIST }
local byId: { [string]: Kit } = {}
for _, kit in LIST do
	byId[kit.id] = kit
end
function BrandKits.get(id: string): Kit?
	return byId[id]
end

return table.freeze(BrandKits)
