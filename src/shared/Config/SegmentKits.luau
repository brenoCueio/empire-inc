--!strict
--[[
	SegmentKits: equipamentos dos negócios descritos por peças simples, no mesmo
	formato do DecorKits (o ItemModel desenha os dois na forma "kit").

	O modelo mora aqui; a função mora nas tabelas de sempre: expositor em
	Store.DISPLAYS, caixa em Store.CHECKOUTS, guichê em Store.TELLERS e o lado
	de uso em AccessNeeds. Variações de mesmo preço, tamanho e função usam o
	mesmo `family` (id da peça que abre o cartão).

	Frente = +Z. Prateleira de mercadoria é uma caixa de até 0,6 de altura com
	pelo menos 30% da fundura do móvel, a 0,8 ou mais do topo, e com 0,7 de vão
	até a próxima (ver GoodsBuild.levels). Módulo PURO.
]]

local DecorKits = if script ~= nil
	then require(script.Parent.DecorKits)
	else (require :: any)("./DecorKits")

type Piece = DecorKits.Piece
type Rgb = { number }
export type Kit = DecorKits.Kit & {
	category: string,
	layer: string,
	tags: {
		at: { string },
		seg: { string },
		style: { string }?,
		words: string?,
		family: string?,
	},
}

local STEEL: Rgb = { 196, 201, 208 }
local STEEL_DARK: Rgb = { 120, 126, 135 }
local DARK: Rgb = { 36, 38, 44 }
local WHITE: Rgb = { 240, 241, 243 }
local GLASS: Rgb = { 196, 226, 240 }
local GOLD: Rgb = { 212, 175, 90 }
local GREEN: Rgb = { 70, 200, 120 }
local SCREEN: Rgb = { 70, 150, 220 }

-- Caixa: nome, tamanho, posição, cor (nil = cor da peça), material.
local function box(
	n: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number,
	c: Rgb?,
	m: string?
): Piece
	return { n = n, k = "box", s = { sx, sy, sz }, p = { x, y, z }, c = c, m = m }
end

local function cyl(
	n: string,
	w: number,
	h: number,
	x: number,
	y: number,
	z: number,
	c: Rgb?,
	m: string?
): Piece
	return { n = n, k = "cyl", s = { w, h, w }, p = { x, y, z }, c = c, m = m }
end

local function glass(
	n: string,
	sx: number,
	sy: number,
	sz: number,
	x: number,
	y: number,
	z: number
): Piece
	local p = box(n, sx, sy, sz, x, y, z, GLASS, "Glass")
	p.t = 0.65
	return p
end

local function glow(p: Piece): Piece
	p.m = "Neon"
	p.glow = true
	return p
end

local function tilt(p: Piece, rx: number): Piece
	p.r = { rx, 0, 0 }
	return p
end

-- Monitor do operador (virado para trás) e leitor de cartão do cliente.
local function register(out: { Piece }, x: number, top: number)
	table.insert(out, box("Drawer", 1.5, 0.35, 1.2, x, top + 0.18, -0.3, DARK, "Metal"))
	table.insert(out, box("Stem", 0.2, 0.7, 0.2, x, top + 0.65, -0.1, DARK, "Metal"))
	table.insert(
		out,
		tilt(box("Monitor", 1.3, 0.85, 0.12, x, top + 1.15, -0.1, DARK, "SmoothPlastic"), 0.2)
	)
	table.insert(
		out,
		glow(tilt(box("OperatorView", 1.1, 0.65, 0.04, x, top + 1.15, -0.2, SCREEN), 0.2))
	)
	table.insert(out, box("CardReader", 0.35, 0.2, 0.5, x - 1.4, top + 0.1, 0.9, DARK))
end

local LIST: { Kit } = {}

local function add(
	id: string,
	category: string,
	w: number,
	d: number,
	h: number,
	price: number,
	color: Rgb,
	material: string,
	tags: any,
	pieces: { Piece }
)
	table.insert(
		LIST,
		{
			id = id,
			category = category,
			layer = "object",
			w = w,
			d = d,
			h = h,
			price = price,
			color = color,
			material = material,
			tags = tags,
			pieces = pieces,
		} :: Kit
	)
end

-- Balcões com caixa -------------------------------------------------------

local COUNTER_AT = { "functional.checkout.desks", "functional.counters.all" }
local COUNTER_SEG = {
	"supermarket",
	"restaurant",
	"icecream",
	"cafe",
	"electronics",
	"fashion",
	"jewelry",
	"hotel",
	"gym",
}

do
	local pieces = {
		box("Body", 7.6, 2.9, 2.8, 0, 1.65, 0),
		box("Kick", 7.2, 0.2, 2.4, 0, 0.1, 0, DARK),
		box("Top", 8, 0.25, 3.3, 0, 3.2, 0, { 92, 58, 34 }, "Wood"),
	}
	for i = -3, 3 do
		table.insert(
			pieces,
			box(`Slat{i + 4}`, 0.16, 2.5, 0.12, i * 1.15, 1.7, 1.45, { 120, 80, 48 }, "Wood")
		)
	end
	register(pieces, 2, 3.33)
	add("counter_wood", "store", 2, 1, 4.2, 350, { 168, 120, 76 }, "WoodPlanks", {
		at = COUNTER_AT,
		seg = COUNTER_SEG,
		style = { "rustic" },
		words = "balcao caixa madeira atendimento wood checkout",
		family = "counter",
	}, pieces)
end

do
	local pieces = {
		box("Body", 7.6, 2.9, 2.8, 0, 1.65, 0),
		box("Kick", 7.2, 0.2, 2.4, 0, 0.1, 0, DARK),
		box("BandLow", 7.7, 0.12, 2.9, 0, 0.45, 0, GOLD, "Metal"),
		box("BandHigh", 7.7, 0.12, 2.9, 0, 2.9, 0, GOLD, "Metal"),
		box("Top", 8, 0.25, 3.3, 0, 3.2, 0, { 48, 50, 56 }, "Marble"),
	}
	register(pieces, 2, 3.33)
	add("counter_marble", "store", 2, 1, 4.2, 350, { 236, 234, 230 }, "Marble", {
		at = COUNTER_AT,
		seg = COUNTER_SEG,
		style = { "classic" },
		words = "balcao caixa marmore pedra atendimento marble checkout",
		family = "counter",
	}, pieces)
end

do
	local pieces = {
		box("Body", 7.4, 2.9, 2.2, 0, 1.65, -0.3),
		box("Kick", 7.2, 0.2, 2.4, 0, 0.1, 0, DARK),
		glass("FrontGlass", 7.6, 2.5, 0.12, 0, 1.65, 1.35),
		glow(box("Strip", 7.3, 0.1, 0.1, 0, 2.95, 1.2, { 150, 215, 255 })),
		box("Top", 8, 0.2, 3.3, 0, 3.2, 0, WHITE, "SmoothPlastic"),
	}
	register(pieces, 2, 3.3)
	add("counter_glass", "store", 2, 1, 4.2, 350, { 70, 84, 104 }, "SmoothPlastic", {
		at = COUNTER_AT,
		seg = COUNTER_SEG,
		style = { "modern" },
		words = "balcao caixa vidro atendimento glass checkout",
		family = "counter",
	}, pieces)
end

-- Supermercado ------------------------------------------------------------

do
	local pieces = {
		box("Back", 3.6, 5, 0.25, 0, 2.5, -1.45),
		box("Base", 3.6, 0.4, 2.9, 0, 0.2, 0, DARK, "Metal"),
		box("Header", 3.6, 0.7, 0.25, 0, 4.85, -1.2, { 224, 62, 48 }, "SmoothPlastic"),
	}
	for i, y in { 0.55, 1.85, 3.1 } do
		table.insert(pieces, box(`Board{i}`, 3.5, 0.12, 2.5, 0, y, -0.1, WHITE, "Metal"))
		table.insert(
			pieces,
			box(`PriceRail{i}`, 3.5, 0.24, 0.06, 0, y, 1.2, { 250, 206, 60 }, "SmoothPlastic")
		)
	end
	for _, sx in { -1, 1 } do
		table.insert(
			pieces,
			box(if sx < 0 then "PostL" else "PostR", 0.12, 5, 0.3, sx * 1.8, 2.5, -1.3, STEEL_DARK)
		)
	end
	add("gondola_end", "store", 1, 1, 5.2, 130, { 214, 220, 228 }, "Metal", {
		at = { "functional.displays.shelves" },
		seg = { "supermarket" },
		words = "ponta de gondola prateleira promocao oferta endcap end cap shelf",
	}, pieces)
end

-- Banca em dois degraus: bandeja da frente baixa, a de trás mais alta.
local function produce(id: string, color: Rgb, material: string, frame: Rgb, style: string)
	local pieces = {
		box("TrayFront", 7.4, 0.2, 1.9, 0, 1.4, 0.85),
		box("TrayBack", 7.4, 0.2, 1.9, 0, 2.3, -0.95),
		box("LipFront", 7.6, 0.4, 0.14, 0, 1.5, 1.85),
		box("LipMid", 7.6, 0.4, 0.12, 0, 2.35, 0),
		box("Skirt", 7.3, 1, 2.6, 0, 0.75, -0.1),
		box("Back", 7.6, 3.4, 0.16, 0, 2.5, -1.9),
		box("Awning", 7.9, 0.14, 2, 0, 5.1, -0.8, { 62, 142, 76 }, "Fabric"),
		box("Valance", 7.9, 0.4, 0.1, 0, 4.9, 0.2, { 236, 240, 230 }, "Fabric"),
	}
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		table.insert(pieces, box("Post" .. side, 0.2, 5, 0.2, sx * 3.7, 2.5, -1.8, frame))
		table.insert(pieces, box("Side" .. side, 0.12, 1.4, 3.7, sx * 3.75, 1.6, 0, frame))
		table.insert(pieces, box("Foot" .. side, 0.3, 0.3, 2.8, sx * 3.4, 0.15, 0, DARK, "Metal"))
	end
	add(id, "store", 2, 1, 5.2, 260, color, material, {
		at = { "functional.displays.food", "functional.displays.shelves" },
		seg = { "supermarket" },
		style = { style },
		words = "hortifruti frutas verduras legumes feira banca produce fruit vegetables",
		family = "produce_stand",
	}, pieces)
end
produce("produce_stand", { 176, 128, 80 }, "WoodPlanks", { 112, 76, 46 }, "rustic")
produce("produce_stand_metal", { 58, 62, 70 }, "Metal", { 36, 38, 44 }, "modern")

do
	-- Ilha de congelados, usada pelos dois lados: duas cubas em alturas
	-- diferentes, para a mercadoria caber em dois níveis.
	local pieces = {
		box("Base", 11.4, 0.6, 7.4, 0, 0.3, 0, DARK, "Metal"),
		box("TubFront", 10.8, 0.2, 3.5, 0, 0.95, 1.8, { 226, 240, 250 }, "SmoothPlastic"),
		box("TubBack", 10.8, 0.2, 3.5, 0, 1.75, -1.8, { 226, 240, 250 }, "SmoothPlastic"),
		box("Divider", 10.8, 1.6, 0.2, 0, 1.4, 0, WHITE, "SmoothPlastic"),
		box("WallFront", 11.6, 1.9, 0.3, 0, 1.55, 3.65),
		box("WallBack", 11.6, 2.3, 0.3, 0, 1.75, -3.65),
		box("WallL", 0.3, 2.3, 7.5, -5.65, 1.75, 0),
		box("WallR", 0.3, 2.3, 7.5, 5.65, 1.75, 0),
		box("StripeFront", 11.62, 0.3, 0.32, 0, 1.5, 3.66, { 56, 148, 214 }, "SmoothPlastic"),
		box("StripeBack", 11.62, 0.3, 0.32, 0, 1.5, -3.66, { 56, 148, 214 }, "SmoothPlastic"),
		glass("GuardFront", 11.4, 0.5, 0.1, 0, 2.75, 3.65),
		glass("GuardBack", 11.4, 0.3, 0.1, 0, 3.05, -3.65),
		glow(box("LightL", 0.1, 0.1, 7, -5.45, 2.85, 0, { 205, 236, 255 })),
		glow(box("LightR", 0.1, 0.1, 7, 5.45, 2.85, 0, { 205, 236, 255 })),
	}
	add("freezer_island", "store", 3, 2, 3.2, 1_600, WHITE, "SmoothPlastic", {
		at = { "functional.cooling.all", "functional.displays.food" },
		seg = { "supermarket" },
		words = "freezer ilha congelados gelados horizontal frozen island chest",
	}, pieces)
end

do
	local pieces = {
		box("Back", 7.6, 6.3, 0.25, 0, 3.15, -1.6),
		box("SideL", 0.25, 6.3, 3.3, -3.7, 3.15, 0),
		box("SideR", 0.25, 6.3, 3.3, 3.7, 3.15, 0),
		box("Top", 7.6, 0.8, 3.3, 0, 6.1, 0, { 40, 92, 150 }, "SmoothPlastic"),
		box("Kick", 7.4, 0.5, 3.1, 0, 0.25, 0, DARK, "Metal"),
		box("Middle", 0.15, 5.1, 3, 0, 3.1, 0),
		glow(box("Light", 7, 0.1, 0.2, 0, 5.6, 1.2, { 205, 236, 255 })),
	}
	for i, y in { 0.95, 2.1, 3.25, 4.4 } do
		for _, sx in { -1, 1 } do
			table.insert(
				pieces,
				box(
					`Board{i}{if sx < 0 then "L" else "R"}`,
					3.45,
					0.1,
					2.6,
					sx * 1.82,
					y,
					-0.15,
					STEEL,
					"Metal"
				)
			)
		end
	end
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		table.insert(pieces, glass("Door" .. side, 3.55, 5, 0.1, sx * 1.84, 3.1, 1.6))
		table.insert(
			pieces,
			box("Handle" .. side, 0.12, 1.8, 0.14, sx * 0.4, 3.1, 1.72, STEEL_DARK, "Metal")
		)
	end
	add("freezer_upright", "store", 2, 1, 6.5, 800, WHITE, "SmoothPlastic", {
		at = { "functional.cooling.all", "functional.displays.food" },
		seg = { "supermarket", "restaurant", "icecream" },
		words = "freezer vertical congelados porta de vidro geladeira frozen upright",
	}, pieces)
end

-- Balcão refrigerado com vidro: açougue e frios mudam de cor e de placa.
local function chilled(id: string, accent: Rgb, body: Rgb, words: string)
	add(id, "store", 2, 1, 4.4, 900, body, "SmoothPlastic", {
		at = { "functional.cooling.all", "functional.displays.food" },
		seg = { "supermarket" },
		words = words,
		family = "butcher_counter",
	}, {
		box("Kick", 7.4, 0.4, 3, 0, 0.2, 0, DARK, "Metal"),
		box("Base", 7.7, 0.8, 3.3, 0, 0.8, 0),
		box("Stripe", 7.72, 0.25, 3.32, 0, 0.9, 0, accent, "SmoothPlastic"),
		box("TrayLow", 7.3, 0.12, 2.5, 0, 1.3, 0.2, STEEL, "Metal"),
		box("TrayHigh", 7.3, 0.12, 2, 0, 2.5, -0.1, STEEL, "Metal"),
		box("BackPanel", 7.7, 2.6, 0.2, 0, 2.5, -1.5),
		box("EndL", 0.15, 2.6, 3, -3.78, 2.5, 0),
		box("EndR", 0.15, 2.6, 3, 3.78, 2.5, 0),
		glass("Front", 7.4, 2.5, 0.1, 0, 2.45, 1.5),
		box("Top", 7.8, 0.18, 2.4, 0, 3.9, -0.4, STEEL, "Metal"),
		glow(box("Light", 7.2, 0.1, 0.2, 0, 3.75, 0.6, { 255, 240, 226 })),
		box("Scale", 1.1, 0.35, 0.9, 2.4, 4.16, -0.5, DARK),
		box("ScalePlate", 1, 0.08, 0.8, 2.4, 4.37, -0.5, STEEL, "Metal"),
	})
end
chilled(
	"butcher_counter",
	{ 190, 40, 44 },
	WHITE,
	"acougue carnes balcao refrigerado vitrine fria butcher meat"
)
chilled(
	"deli_counter",
	{ 232, 180, 60 },
	{ 92, 70, 52 },
	"frios queijos presunto laticinios balcao refrigerado deli cheese cold cuts"
)

do
	local pieces = {
		box("Back", 7.5, 4, 0.15, 0, 2.1, -1.5),
		box("Header", 7.7, 0.5, 0.3, 0, 4.15, -1.35, { 104, 66, 38 }, "Wood"),
	}
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		table.insert(pieces, box("Side" .. side, 0.25, 4, 3, sx * 3.7, 2, 0))
	end
	for i, y in { 0.45, 1.65, 2.8 } do
		table.insert(pieces, box(`Board{i}`, 7.2, 0.14, 2.7, 0, y, 0, { 204, 160, 108 }, "Wood"))
		table.insert(
			pieces,
			box(`Edge{i}`, 7.2, 0.35, 0.1, 0, y + 0.1, 1.4, { 104, 66, 38 }, "Wood")
		)
	end
	add("bread_rack", "store", 2, 1, 4.2, 900, { 168, 118, 72 }, "WoodPlanks", {
		at = { "functional.displays.food" },
		seg = { "supermarket", "cafe" },
		style = { "rustic" },
		words = "paes padaria estante pao bread bakery rack",
		family = "pastry_case",
	}, pieces)
end

-- Restaurante -------------------------------------------------------------

do
	local pieces = {
		box("Body", 7.4, 5.2, 3.2, 0, 2.9, 0),
		box("Kick", 7, 0.3, 2.8, 0, 0.15, 0, DARK, "Metal"),
		box("Panel", 1.5, 5, 0.1, 2.9, 2.9, 1.62, { 52, 55, 62 }, "Metal"),
		glow(box("Display", 1, 0.5, 0.06, 2.9, 4.6, 1.7, { 255, 150, 60 })),
	}
	for i, y in { 1.75, 4.05 } do
		table.insert(pieces, box(`Door{i}`, 5.2, 2.1, 0.14, -0.75, y, 1.62, STEEL_DARK, "Metal"))
		table.insert(pieces, glow(box(`Heat{i}`, 4, 1.1, 0.06, -0.75, y, 1.7, { 226, 120, 50 })))
		table.insert(pieces, box(`Handle{i}`, 4.6, 0.14, 0.2, -0.75, y + 0.85, 1.8, WHITE, "Metal"))
		table.insert(pieces, cyl(`Knob{i}`, 0.5, 0.2, 2.9, y - 0.6, 1.72, WHITE, "Metal"))
		local knob = pieces[#pieces]
		knob.r = { math.pi / 2, 0, 0 }
	end
	table.insert(pieces, cyl("Vent", 0.9, 0.5, -2, 5.75, -0.7, STEEL_DARK, "Metal"))
	add("oven_industrial", "store", 2, 1, 6, 1_800, STEEL, "Metal", {
		at = { "functional.production.food" },
		seg = { "restaurant" },
		style = { "industrial" },
		words = "forno industrial assar cozinha oven kitchen",
	}, pieces)
end

do
	add("fryer", "store", 1, 1, 4.6, 900, STEEL, "Metal", {
		at = { "functional.production.food" },
		seg = { "restaurant" },
		style = { "industrial" },
		words = "fritadeira fritura batata oleo cozinha fryer fries kitchen",
	}, {
		box("Body", 3.4, 2.9, 3, 0, 1.65, 0),
		box("Kick", 3, 0.2, 2.6, 0, 0.1, 0, DARK, "Metal"),
		box("OilL", 1.3, 0.1, 2, -0.78, 3.12, 0.2, { 206, 150, 46 }, "Glass"),
		box("OilR", 1.3, 0.1, 2, 0.78, 3.12, 0.2, { 206, 150, 46 }, "Glass"),
		box("BasketL", 1.1, 0.5, 1.5, -0.78, 3.42, 0.2, STEEL_DARK, "DiamondPlate"),
		box("FriesL", 0.9, 0.16, 1.3, -0.78, 3.72, 0.2, { 244, 204, 96 }, "SmoothPlastic"),
		box("BasketR", 1.1, 0.5, 1.5, 0.78, 3.42, 0.2, STEEL_DARK, "DiamondPlate"),
		box("HandleL", 0.14, 0.14, 1, -0.78, 3.75, 1.4, DARK, "SmoothPlastic"),
		box("HandleR", 0.14, 0.14, 1, 0.78, 3.75, 1.4, DARK, "SmoothPlastic"),
		box("Splash", 3.4, 1.4, 0.16, 0, 3.8, -1.4),
		box("Panel", 3, 0.6, 0.08, 0, 2.5, 1.52, DARK, "Metal"),
		glow(box("LightOn", 0.3, 0.2, 0.06, -1, 2.5, 1.58, { 90, 220, 120 })),
	})
end

do
	local pieces = {
		box("Body", 11.4, 2.5, 2.7, 0, 1.45, -0.2),
		box("Kick", 11, 0.2, 2.4, 0, 0.1, -0.2, DARK, "Metal"),
		box("Top", 11.6, 0.2, 3, 0, 2.8, -0.2, STEEL, "Metal"),
		box("TrayRail", 11.4, 0.12, 0.7, 0, 2.5, 1.55, STEEL, "Metal"),
		glass("Sneeze", 11.2, 1.3, 0.1, 0, 4.4, 0.9),
		box("Canopy", 11.4, 0.2, 1.8, 0, 5.1, 0, DARK, "Metal"),
		glow(box("HeatLamp", 10.8, 0.1, 0.4, 0, 4.97, 0, { 255, 190, 110 })),
	}
	local foods =
		{ { 236, 232, 214 }, { 110, 62, 38 }, { 206, 84, 44 }, { 92, 156, 72 }, { 232, 196, 96 } }
	for i, c in foods do
		local x = (i - 3) * 2.15
		table.insert(pieces, box(`Pan{i}`, 1.9, 0.16, 2, x, 2.94, -0.2, STEEL_DARK, "Metal"))
		table.insert(pieces, box(`Food{i}`, 1.6, 0.16, 1.7, x, 3.06, -0.2, c, "Sand"))
	end
	for _, sx in { -1, 1 } do
		table.insert(
			pieces,
			box(if sx < 0 then "PostL" else "PostR", 0.2, 2.2, 0.2, sx * 5.5, 4, 0, DARK, "Metal")
		)
	end
	add("buffet_counter", "store", 3, 1, 5.2, 2_700, { 122, 82, 52 }, "WoodPlanks", {
		at = { "functional.production.food", "functional.counters.all" },
		seg = { "restaurant" },
		words = "buffet self service comida por quilo balcao quente pratos hot",
	}, pieces)
end

-- Bancadas de preparo: mesmo corpo, três tampos.
local function prep(
	id: string,
	color: Rgb,
	material: string,
	top: Rgb,
	topMat: string,
	words: string
)
	local pieces = {
		box("Top", 7.8, 0.22, 3.3, 0, 3, 0, top, topMat),
		box("Shelf", 7.2, 0.14, 2.8, 0, 0.9, 0),
		box("Board", 1.7, 0.12, 1.1, -1.8, 3.17, 0.3, { 214, 170, 112 }, "Wood"),
		box("Knife", 0.9, 0.05, 0.14, -1.7, 3.26, 0.3, STEEL, "Metal"),
		cyl("Bowl", 1.1, 0.45, 1.3, 3.34, -0.3, STEEL, "Metal"),
		cyl("PotLow", 1.4, 0.9, -2, 1.42, 0, STEEL_DARK, "Metal"),
		box("Crate", 1.8, 0.8, 1.6, 1.7, 1.37, 0, { 74, 120, 168 }, "SmoothPlastic"),
	}
	for i, p in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		table.insert(pieces, box(`Leg{i}`, 0.25, 2.9, 0.25, p[1] * 3.6, 1.45, p[2] * 1.4))
	end
	add(id, "furniture", 2, 1, 3.6, 300, color, material, {
		at = { "functional.counters.all", "functional.production.support" },
		seg = { "restaurant", "cafe", "icecream" },
		words = words,
		family = "prep_table_steel",
	}, pieces)
end
prep(
	"prep_table_steel",
	STEEL_DARK,
	"Metal",
	STEEL,
	"Metal",
	"bancada preparo inox aco cozinha steel prep bench"
)
prep(
	"prep_table_wood",
	{ 126, 84, 50 },
	"Wood",
	{ 206, 156, 100 },
	"WoodPlanks",
	"bancada preparo madeira cozinha wood prep bench"
)
prep(
	"prep_table_marble",
	DARK,
	"Metal",
	{ 238, 236, 232 },
	"Marble",
	"bancada preparo marmore confeitaria cozinha marble prep bench"
)

do
	local pieces = {
		box("TopBack", 7.8, 0.2, 0.6, 0, 3, -1.35),
		box("TopFront", 7.8, 0.2, 0.5, 0, 3, 1.4),
		box("TopL", 0.5, 0.2, 2.2, -3.65, 3, 0.05),
		box("TopMid", 0.5, 0.2, 2.2, 0, 3, 0.05),
		box("TopR", 0.5, 0.2, 2.2, 3.65, 3, 0.05),
		box("Splash", 7.8, 1, 0.14, 0, 3.5, -1.58),
		box("Shelf", 7.2, 0.14, 2.8, 0, 0.9, 0),
		cyl("FaucetStem", 0.18, 1.5, 0, 3.85, -1.25, WHITE, "Metal"),
		box("FaucetNeck", 0.18, 0.18, 1.3, 0, 4.55, -0.65, WHITE, "Metal"),
		cyl("FaucetTip", 0.2, 0.4, 0, 4.35, -0.05, WHITE, "Metal"),
	}
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		local x = sx * 1.83
		table.insert(pieces, box("Tub" .. side, 3.15, 0.15, 2.2, x, 2, 0.05, STEEL_DARK))
		table.insert(pieces, box("TubFace" .. side, 3.15, 1, 0.12, x, 2.45, 1.2, STEEL_DARK))
		table.insert(pieces, box("Water" .. side, 3, 0.06, 2.1, x, 2.3, 0.05, GLASS, "Glass"))
	end
	for i, p in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		table.insert(pieces, box(`Leg{i}`, 0.25, 2.9, 0.25, p[1] * 3.6, 1.45, p[2] * 1.4))
	end
	add("sink_industrial", "furniture", 2, 1, 4.6, 420, STEEL, "Metal", {
		at = { "functional.production.support" },
		seg = { "restaurant", "cafe", "icecream" },
		style = { "industrial" },
		words = "pia industrial cuba inox lavar cozinha torneira sink",
	}, pieces)
end

do
	add("dishwasher_industrial", "furniture", 1, 1, 5.6, 950, STEEL, "Metal", {
		at = { "functional.production.support" },
		seg = { "restaurant", "cafe" },
		style = { "industrial" },
		words = "lava loucas maquina de lavar pratos cozinha dishwasher",
	}, {
		box("Base", 3.4, 2.5, 3.2, 0, 1.35, 0),
		box("Kick", 3, 0.2, 2.8, 0, 0.1, 0, DARK, "Metal"),
		box("Hood", 3.5, 1.7, 3.2, 0, 4.4, 0),
		box("Rack", 2.8, 0.14, 2.6, 0, 2.7, 0, { 74, 120, 168 }, "SmoothPlastic"),
		cyl("Plates", 1.2, 0.5, 0, 3, 0.3, WHITE, "SmoothPlastic"),
		box("PostL", 0.2, 2.4, 0.2, -1.6, 3.7, -1.5, STEEL_DARK, "Metal"),
		box("PostR", 0.2, 2.4, 0.2, 1.6, 3.7, -1.5, STEEL_DARK, "Metal"),
		box("Lever", 3.2, 0.16, 0.16, 0, 3.75, 1.75, DARK, "Metal"),
		box("Panel", 2.6, 0.5, 0.06, 0, 2.1, 1.62, DARK, "SmoothPlastic"),
		glow(box("LightOn", 0.5, 0.2, 0.05, 0.8, 2.1, 1.67, { 90, 200, 255 })),
	})
end

do
	-- Coifa: fica na camada do teto, por cima do fogão ou do forno.
	add("range_hood", "furniture", 2, 1, 3.6, 480, STEEL, "Metal", {
		at = { "functional.production.support" },
		seg = { "restaurant" },
		style = { "industrial" },
		words = "coifa exaustor fumaca duto cozinha range hood exhaust",
	}, {
		box("Skirt", 7.8, 0.5, 3.6, 0, 8.55, 0),
		box("Cone", 6, 0.6, 2.8, 0, 9.1, 0),
		box("Neck", 3.6, 0.5, 2, 0, 9.65, 0),
		box("Duct", 1.8, 1.9, 1.5, 0, 10.85, 0, STEEL_DARK, "Metal"),
		box("Filter", 7.2, 0.1, 3, 0, 8.28, 0, DARK, "DiamondPlate"),
		glow(box("Lamp", 2, 0.08, 0.4, 0, 8.22, 0.8, { 255, 240, 214 })),
	})
	LIST[#LIST].layer = "ceiling"
end

-- Banco -------------------------------------------------------------------

local function teller(
	id: string,
	color: Rgb,
	material: string,
	trim: Rgb,
	top: Rgb,
	topMat: string,
	style: string,
	words: string
)
	local pieces = {
		box("Body", 7.7, 3.3, 2.8, 0, 1.85, 0),
		box("Kick", 7.4, 0.2, 2.5, 0, 0.1, 0, DARK),
		box("Trim", 7.8, 0.14, 2.9, 0, 3.2, 0, trim, "Metal"),
		box("Top", 8, 0.2, 3.3, 0, 3.6, 0, top, topMat),
		glass("GlassL", 2.9, 2.5, 0.12, -2.5, 5.05, 0.3),
		glass("GlassR", 2.9, 2.5, 0.12, 2.5, 5.05, 0.3),
		glass("GlassMid", 2, 1.6, 0.12, 0, 5.5, 0.3),
		box("Lintel", 7.9, 0.5, 0.4, 0, 6.5, 0.3, trim, "Metal"),
		glow(box("Number", 1.1, 0.32, 0.06, 0, 6.5, 0.53, GREEN)),
		box("Tray", 1.6, 0.08, 1.2, 0, 3.74, 0.4, STEEL, "Metal"),
		box("Monitor", 1.3, 0.9, 0.12, 2.2, 4.45, -0.8, DARK),
		glow(box("OperatorView", 1.1, 0.7, 0.04, 2.2, 4.45, -0.88, SCREEN)),
		box("Stem", 0.2, 0.4, 0.2, 2.2, 3.9, -0.75, DARK, "Metal"),
	}
	for _, sx in { -1, 1 } do
		table.insert(
			pieces,
			box(
				if sx < 0 then "PostL" else "PostR",
				0.2,
				2.8,
				0.3,
				sx * 3.85,
				5.1,
				0.3,
				trim,
				"Metal"
			)
		)
	end
	for i = -1, 1 do
		table.insert(pieces, box(`Panel{i + 2}`, 2.1, 2.1, 0.1, i * 2.45, 1.75, 1.42, top, topMat))
	end
	add(id, "store", 2, 1, 4, 1_600, color, material, {
		at = { "functional.checkout.bank" },
		seg = { "bank" },
		style = { style },
		words = words,
		family = "bank_teller",
	}, pieces)
end
teller(
	"bank_teller_marble",
	{ 232, 229, 222 },
	"Marble",
	GOLD,
	{ 64, 66, 72 },
	"Marble",
	"classic",
	"guiche banco marmore atendente caixa bank teller marble"
)
teller(
	"bank_teller_modern",
	{ 44, 62, 96 },
	"SmoothPlastic",
	{ 176, 184, 196 },
	WHITE,
	"SmoothPlastic",
	"modern",
	"guiche banco moderno vidro atendente caixa bank teller modern"
)

do
	local pieces = {
		box("Top", 6.6, 0.22, 2.8, 0, 2.9, -0.6),
		box("Modesty", 6, 2, 0.16, 0, 1.8, 0.5),
		box("PedestalL", 1.5, 2.8, 2.4, -2.5, 1.4, -0.6),
		box("PedestalR", 1.5, 2.8, 2.4, 2.5, 1.4, -0.6),
		box("Blotter", 2, 0.04, 1.2, 0, 3.03, -0.9, { 44, 74, 62 }, "Fabric"),
		box("Monitor", 1.5, 1, 0.12, 1.8, 3.85, -0.5, DARK),
		glow(box("OperatorView", 1.3, 0.8, 0.04, 1.8, 3.85, -0.58, SCREEN)),
		box("Stem", 0.2, 0.4, 0.2, 1.8, 3.2, -0.45, DARK, "Metal"),
		box("Nameplate", 1.3, 0.3, 0.16, -0.2, 3.16, 0.55, GOLD, "Metal"),
		cyl("LampBase", 0.5, 0.1, -2.4, 3.06, -0.6, GOLD, "Metal"),
		cyl("LampStem", 0.1, 0.9, -2.4, 3.5, -0.6, GOLD, "Metal"),
		box("LampShade", 1.1, 0.3, 0.5, -2.4, 4.05, -0.6, { 40, 120, 84 }, "Glass"),
		-- Cadeira do gerente, atrás.
		box("BossSeat", 1.9, 0.35, 1.7, 0, 1.9, -2.9, DARK, "Fabric"),
		box("BossBack", 1.9, 2.4, 0.35, 0, 3.2, -3.65, DARK, "Fabric"),
		cyl("BossStem", 0.3, 1.5, 0, 0.95, -2.9, STEEL, "Metal"),
		cyl("BossFoot", 1.5, 0.15, 0, 0.1, -2.9, STEEL, "Metal"),
	}
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		local x = sx * 1.7
		table.insert(
			pieces,
			box("GuestSeat" .. side, 1.7, 0.3, 1.6, x, 1.8, 2.6, { 60, 84, 128 }, "Fabric")
		)
		table.insert(
			pieces,
			box("GuestBack" .. side, 1.7, 1.7, 0.25, x, 2.8, 3.45, { 60, 84, 128 }, "Fabric")
		)
		table.insert(pieces, box("GuestBase" .. side, 1.3, 1.65, 1.2, x, 0.83, 2.6, STEEL, "Metal"))
	end
	add("manager_desk", "furniture", 2, 2, 4.4, 680, { 110, 70, 44 }, "Wood", {
		at = { "furniture.tables.work" },
		seg = { "bank", "office", "dealership" },
		style = { "classic" },
		words = "mesa gerente escritorio atendimento reuniao manager desk office",
	}, pieces)
end

do
	add("money_counter", "furniture", 1, 1, 4.6, 380, { 62, 68, 80 }, "Metal", {
		at = { "functional.checkout.bank" },
		seg = { "bank" },
		words = "contadora maquina de contar dinheiro cedulas notas money cash counter",
	}, {
		box("Cabinet", 2.8, 2.8, 2.4, 0, 1.4, 0),
		box("DoorLine", 2.4, 2.3, 0.06, 0, 1.4, 1.22, { 84, 92, 106 }, "Metal"),
		box("Knob", 0.14, 0.6, 0.14, 0.9, 1.5, 1.3, STEEL, "Metal"),
		box("Machine", 1.9, 1, 1.5, 0, 3.3, -0.1, WHITE, "SmoothPlastic"),
		tilt(box("Hopper", 1.5, 0.7, 0.12, 0, 4.1, -0.5, DARK), -0.35),
		tilt(box("NotesIn", 1.2, 0.5, 0.25, 0, 4.1, -0.28, { 120, 178, 124 }, "Fabric"), -0.35),
		box("Outlet", 1.5, 0.45, 0.5, 0, 3.05, 0.7, DARK),
		box("NotesOut", 1.2, 0.25, 0.5, 0, 3.1, 0.8, { 120, 178, 124 }, "Fabric"),
		glow(box("Display", 0.8, 0.25, 0.05, 0, 3.6, 0.68, GREEN)),
	})
end

do
	add("ticket_totem", "furniture", 1, 1, 5, 260, { 40, 52, 84 }, "SmoothPlastic", {
		at = { "functional.checkout.queues" },
		seg = { "bank", "restaurant", "supermarket" },
		style = { "modern" },
		words = "senha painel totem fila atendimento ticket queue number",
	}, {
		cyl("Foot", 2.2, 0.2, 0, 0.1, 0, DARK, "Metal"),
		box("Column", 1.2, 3.6, 0.7, 0, 2, 0),
		tilt(box("Head", 1.5, 1.3, 0.35, 0, 4.3, 0, WHITE, "SmoothPlastic"), -0.2),
		glow(tilt(box("Screen", 1.2, 0.8, 0.05, 0, 4.42, 0.18, SCREEN), -0.2)),
		box("Slot", 0.7, 0.14, 0.1, 0, 3.2, 0.36, DARK),
		box("Ticket", 0.5, 0.35, 0.04, 0, 3, 0.4, WHITE, "SmoothPlastic"),
	})
end

local SegmentKits = { LIST = LIST }

local byId: { [string]: Kit } = {}
for _, k in LIST do
	byId[k.id] = k
end

function SegmentKits.get(id: string): Kit?
	return byId[id]
end

return SegmentKits
