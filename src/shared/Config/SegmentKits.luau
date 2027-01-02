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
-- Fundo dos congelados: escuro, para o vidro e a mercadoria aparecerem.
local COLD: Rgb = { 44, 60, 80 }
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
		box("TubFront", 10.8, 0.2, 3.5, 0, 0.95, 1.8, COLD, "SmoothPlastic"),
		box("TubBack", 10.8, 0.2, 3.5, 0, 1.75, -1.8, COLD, "SmoothPlastic"),
		box("Divider", 10.8, 1.6, 0.2, 0, 1.4, 0, COLD, "SmoothPlastic"),
		box("WallFront", 11.6, 1.2, 0.3, 0, 1.2, 3.65),
		box("WallBack", 11.6, 1.5, 0.3, 0, 1.35, -3.65),
		box("WallL", 0.3, 2.3, 7.5, -5.65, 1.75, 0),
		box("WallR", 0.3, 2.3, 7.5, 5.65, 1.75, 0),
		box("StripeFront", 11.62, 0.3, 0.32, 0, 1.2, 3.66, { 56, 148, 214 }, "SmoothPlastic"),
		box("StripeBack", 11.62, 0.3, 0.32, 0, 1.2, -3.66, { 56, 148, 214 }, "SmoothPlastic"),
		glass("GuardFront", 11, 1.05, 0.1, 0, 2.32, 3.65),
		glass("GuardBack", 11, 0.95, 0.1, 0, 2.57, -3.65),
		box("RimFront", 11.6, 0.12, 0.24, 0, 2.9, 3.65, STEEL_DARK, "Metal"),
		box("RimBack", 11.6, 0.12, 0.24, 0, 3.1, -3.65, STEEL_DARK, "Metal"),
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
		box("Middle", 0.15, 5.1, 3, 0, 3.1, 0, COLD),
		box("Liner", 7.2, 5.2, 0.06, 0, 3.1, -1.44, COLD, "SmoothPlastic"),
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
		-- Moldura escura em volta do vidro: a porta se lê de longe.
		for i, y in { 0.66, 5.54 } do
			table.insert(
				pieces,
				box(`Rail{i}{side}`, 3.55, 0.16, 0.16, sx * 1.84, y, 1.6, DARK, "Metal")
			)
		end
		for i, x in { 0.12, 3.56 } do
			table.insert(
				pieces,
				box(`Stile{i}{side}`, 0.14, 5, 0.16, sx * x, 3.1, 1.6, DARK, "Metal")
			)
		end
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

-- Cafeteria ---------------------------------------------------------------

-- Balcão de café pronto para o barista: máquina, moedor e xícaras.
local function coffeeBar(
	id: string,
	color: Rgb,
	material: string,
	top: Rgb,
	topMat: string,
	machine: Rgb,
	trim: Rgb,
	style: string,
	words: string
)
	local pieces = {
		box("Body", 7.6, 2.8, 2.8, 0, 1.6, 0),
		box("Kick", 7.2, 0.2, 2.4, 0, 0.1, 0, DARK),
		box("Top", 8, 0.22, 3.3, 0, 3.1, 0, top, topMat),
		box("Machine", 2.8, 1.3, 1.6, -1.2, 4.1, -0.2, machine, "Metal"),
		box("DripTray", 2.6, 0.2, 1, -1.2, 3.32, 0.7, STEEL_DARK, "Metal"),
		box("MachineTop", 2.9, 0.12, 1.7, -1.2, 4.8, -0.2, trim, "Metal"),
		box("GroupL", 0.35, 0.3, 0.5, -1.9, 3.85, 0.8, trim, "Metal"),
		box("GroupR", 0.35, 0.3, 0.5, -0.5, 3.85, 0.8, trim, "Metal"),
		box("GrinderBase", 0.8, 1, 0.9, 1.3, 3.7, -0.2, machine, "Metal"),
		cyl("GrinderHopper", 0.75, 0.6, 1.3, 4.5, -0.2, { 92, 58, 36 }, "Glass"),
		glow(box("PowerLight", 0.25, 0.12, 0.05, -1.2, 4.4, 0.63, { 255, 170, 80 })),
	}
	for i = 0, 2 do
		local x = -2 + i * 0.8
		table.insert(pieces, cyl(`CupTop{i}`, 0.45, 0.35, x, 5.03, -0.2, WHITE, "SmoothPlastic"))
		table.insert(
			pieces,
			cyl(`CupStack{i}`, 0.42, 0.5 + i * 0.25, 2.4 + i * 0.5, 3.46 + i * 0.125, 0.4, WHITE)
		)
	end
	add(id, "store", 2, 1, 4.4, 1_500, color, material, {
		at = { "functional.production.food" },
		seg = { "cafe" },
		style = { style },
		words = words,
		family = "coffee_machine",
	}, pieces)
end
coffeeBar(
	"coffee_bar_classic",
	{ 112, 70, 42 },
	"WoodPlanks",
	{ 236, 232, 224 },
	"Marble",
	{ 176, 54, 44 },
	GOLD,
	"classic",
	"cafe espresso maquina barista classico retro coffee machine"
)
coffeeBar(
	"coffee_bar_modern",
	{ 52, 56, 64 },
	"SmoothPlastic",
	{ 196, 150, 100 },
	"Wood",
	{ 40, 42, 48 },
	STEEL,
	"modern",
	"cafe espresso maquina barista moderno coffee machine"
)

add("coffee_grinder_station", "furniture", 1, 1, 5, 320, { 112, 70, 42 }, "WoodPlanks", {
	at = { "functional.production.support" },
	seg = { "cafe" },
	style = { "rustic" },
	words = "moedor graos cafe torrado silo coffee grinder beans",
}, {
	box("Cabinet", 3.4, 2.8, 2.8, 0, 1.5, 0),
	box("Kick", 3, 0.2, 2.4, 0, 0.1, 0, DARK),
	box("Top", 3.6, 0.2, 3.1, 0, 3, 0, { 236, 232, 224 }, "Marble"),
	box("Grinder", 0.9, 1.1, 1, -0.9, 3.65, 0.1, DARK, "Metal"),
	cyl("Hopper", 0.85, 0.7, -0.9, 4.55, 0.1, { 92, 58, 36 }, "Glass"),
	cyl("SiloA", 0.8, 1.5, 0.35, 3.85, 0, { 78, 46, 28 }, "Glass"),
	cyl("SiloB", 0.8, 1.5, 1.25, 3.85, 0, { 140, 92, 54 }, "Glass"),
	cyl("LidA", 0.86, 0.14, 0.35, 4.67, 0, STEEL, "Metal"),
	cyl("LidB", 0.86, 0.14, 1.25, 4.67, 0, STEEL, "Metal"),
	box("DoorLine", 0.06, 2.4, 0.06, 0, 1.55, 1.42, DARK),
})

-- Açaí e sorveteria -------------------------------------------------------

do
	local pieces = {
		box("Body", 7.6, 3.1, 2.8, 0, 1.75, 0),
		box("Kick", 7.2, 0.2, 2.4, 0, 0.1, 0, DARK),
		box("Band", 7.7, 0.5, 2.9, 0, 2.6, 0, { 96, 34, 122 }, "SmoothPlastic"),
		box("Top", 8, 0.2, 3.3, 0, 3.4, 0, { 92, 58, 34 }, "Wood"),
		box("TubAcai", 1.5, 0.3, 1.1, -1.4, 3.62, -0.2, { 64, 18, 70 }, "SmoothPlastic"),
		box("TubCream", 1.5, 0.3, 1.1, 0.3, 3.62, -0.2, { 248, 244, 232 }, "SmoothPlastic"),
		box("Sign", 6.5, 0.7, 0.16, 0, 5.75, -1.4, { 96, 34, 122 }, "SmoothPlastic"),
		glow(box("SignLight", 6.3, 0.1, 0.1, 0, 5.3, -1.3, { 214, 150, 255 })),
		cyl("Cups", 0.55, 1.1, 2.9, 4.05, -0.5, WHITE, "SmoothPlastic"),
		cyl("CupsB", 0.55, 0.8, 3.5, 3.9, -0.5, WHITE, "SmoothPlastic"),
	}
	for _, sx in { -1, 1 } do
		table.insert(
			pieces,
			cyl(
				if sx < 0 then "PostL" else "PostR",
				0.24,
				2.6,
				sx * 3.3,
				4.8,
				-1.4,
				{ 150, 110, 66 },
				"Wood"
			)
		)
	end
	local tones = { { 196, 150, 82 }, { 246, 220, 96 }, { 226, 60, 70 }, { 120, 74, 44 } }
	for i, c in tones do
		table.insert(
			pieces,
			cyl(`Topping{i}`, 0.6, 0.35, -3 + i * 0.85, 3.67, 1.1, c, "SmoothPlastic")
		)
	end
	add("acai_station_wood", "store", 2, 1, 4.2, 1_600, { 168, 120, 76 }, "WoodPlanks", {
		at = { "functional.production.food" },
		seg = { "icecream" },
		style = { "tropical" },
		words = "acai balcao complementos montagem madeira acai bowl station",
		family = "acai_station",
	}, pieces)
end

do
	local pieces = {
		box("Base", 7.6, 2.3, 3, 0, 1.35, 0),
		box("Kick", 7.2, 0.2, 2.6, 0, 0.1, 0, DARK),
		box("Stripe", 7.7, 0.35, 3.1, 0, 1.9, 0, { 244, 140, 170 }, "SmoothPlastic"),
		box("Deck", 7.6, 0.16, 3, 0, 2.58, 0, STEEL, "Metal"),
		box("TopShelf", 7.7, 0.14, 1.2, 0, 4.2, -0.8, WHITE, "SmoothPlastic"),
		glow(box("Light", 7.2, 0.08, 0.2, 0, 4.1, -0.3, { 255, 246, 230 })),
		glass("EndL", 0.1, 1.5, 2.6, -3.75, 3.4, 0),
		glass("EndR", 0.1, 1.5, 2.6, 3.75, 3.4, 0),
		tilt(glass("FrontGlass", 7.4, 1.9, 0.1, 0, 3.4, 0.9), -0.55),
		cyl("ConeHolder", 0.7, 0.5, -3, 4.5, -0.8, STEEL, "Metal"),
		cyl("Cones", 0.5, 0.8, -3, 5, -0.8, { 214, 164, 96 }, "SmoothPlastic"),
	}
	local flavors = {
		{ 250, 240, 214 },
		{ 112, 68, 44 },
		{ 244, 140, 160 },
		{ 170, 220, 180 },
		{ 250, 214, 110 },
		{ 150, 190, 236 },
	}
	for i, c in flavors do
		local x = -3.05 + (i - 1) * 1.22
		table.insert(pieces, box(`Pan{i}`, 1.1, 0.14, 2, x, 2.72, -0.2, STEEL_DARK, "Metal"))
		table.insert(pieces, {
			n = `Scoop{i}`,
			k = "ball",
			s = { 0.95, 0.95, 0.95 },
			p = { x, 2.95, 0.2 },
			c = c,
			m = "SmoothPlastic",
		})
		table.insert(pieces, {
			n = `ScoopB{i}`,
			k = "ball",
			s = { 0.95, 0.95, 0.95 },
			p = { x, 2.95, -0.6 },
			c = c,
			m = "SmoothPlastic",
		})
	end
	add("icecream_display", "store", 2, 1, 3.8, 1_700, { 248, 246, 242 }, "SmoothPlastic", {
		at = { "functional.production.food", "functional.cooling.all" },
		seg = { "icecream" },
		words = "sorvete vitrine cubas gelato sabores ice cream display tubs",
		family = "icecream_freezer",
	}, pieces)
end

do
	local pieces = {
		box("Cabinet", 7.4, 2.8, 2.8, 0, 1.5, 0),
		box("Kick", 7, 0.2, 2.4, 0, 0.1, 0, DARK),
		box("Top", 7.8, 0.2, 3.2, 0, 3, 0, { 236, 232, 224 }, "Marble"),
		box("FruitBowl", 1.6, 0.3, 1.2, 2.6, 3.25, 0, { 150, 110, 66 }, "Wood"),
	}
	local drinks = { { 226, 70, 90 }, { 250, 200, 80 }, { 120, 60, 140 } }
	for i, c in drinks do
		local x = -4.1 + i * 1.5
		table.insert(pieces, box(`BlenderBase{i}`, 0.9, 0.6, 0.9, x, 3.4, 0, DARK, "SmoothPlastic"))
		table.insert(pieces, cyl(`Jar{i}`, 0.75, 1.1, x, 4.25, 0, c, "Glass"))
		table.insert(pieces, cyl(`JarLid{i}`, 0.8, 0.15, x, 4.88, 0, DARK, "SmoothPlastic"))
	end
	for i, c in { { 226, 40, 50 }, { 250, 160, 40 }, { 120, 180, 60 } } do
		table.insert(pieces, {
			n = `Fruit{i}`,
			k = "ball",
			s = { 0.5, 0.5, 0.5 },
			p = { 1.6 + i * 0.5, 3.6, 0 },
			c = c,
			m = "SmoothPlastic",
		})
	end
	add("blender_station", "furniture", 2, 1, 5, 360, { 236, 226, 244 }, "SmoothPlastic", {
		at = { "functional.production.support" },
		seg = { "icecream", "cafe", "restaurant" },
		words = "liquidificador vitamina suco batida blender smoothie",
	}, pieces)
end

do
	local pieces = {
		box("Base", 2.8, 0.25, 2.4, 0, 0.13, 0, DARK, "Metal"),
		box("Column", 2.4, 3, 2, 0, 1.7, 0),
		box("Top", 2.8, 0.2, 2.4, 0, 3.3, 0, WHITE, "SmoothPlastic"),
	}
	for i, h in { 1.6, 1.25, 0.9 } do
		local x = -1.6 + i * 0.8
		table.insert(pieces, cyl(`Tube{i}`, 0.68, 0.3, x, 3.55, 0, STEEL, "Metal"))
		table.insert(pieces, cyl(`Cups{i}`, 0.55, h, x, 3.7 + h / 2, 0, WHITE, "SmoothPlastic"))
	end
	table.insert(pieces, box("Napkins", 1, 0.5, 0.6, 0, 3.65, 0.8, { 120, 74, 44 }, "Wood"))
	add("cup_dispenser", "furniture", 1, 1, 5.2, 180, { 244, 140, 170 }, "SmoothPlastic", {
		at = { "functional.production.support" },
		seg = { "icecream", "cafe", "restaurant" },
		words = "porta copos guardanapo dispenser cup holder napkin",
	}, pieces)
end

-- Loja de roupas ----------------------------------------------------------

local CLOTH: { Rgb } = {
	{ 60, 90, 160 },
	{ 200, 84, 74 },
	{ 236, 232, 222 },
	{ 52, 54, 62 },
	{ 104, 150, 112 },
	{ 222, 178, 96 },
	{ 150, 112, 170 },
}

do
	local pieces = {
		box("Back", 7.6, 5.6, 0.2, 0, 2.9, -1.7),
		box("Plinth", 7.6, 0.4, 3, 0, 0.2, -0.3, { 92, 58, 34 }, "Wood"),
		box("TopShelf", 7.6, 0.16, 1.8, 0, 5, -0.8, { 92, 58, 34 }, "Wood"),
		box("Bar", 7.2, 0.12, 0.12, 0, 4.5, -0.5, DARK, "Metal"),
		box("BagA", 1.3, 0.9, 0.7, -2.2, 5.55, -0.8, { 150, 84, 50 }, "Leather"),
		box("BagB", 1.1, 0.8, 0.7, 1.9, 5.5, -0.8, { 40, 42, 48 }, "Leather"),
	}
	for i = 1, 7 do
		table.insert(
			pieces,
			box(`Cloth{i}`, 0.3, 2.4, 1.5, -3.2 + (i - 1) * 1.07, 3.15, -0.5, CLOTH[i], "Fabric")
		)
	end
	for i = 1, 4 do
		table.insert(
			pieces,
			box(
				`Folded{i}`,
				1.3,
				0.5,
				1.4,
				-2.7 + (i - 1) * 1.8,
				0.66,
				-0.2,
				CLOTH[8 - i],
				"Fabric"
			)
		)
	end
	add("clothes_wall", "store", 2, 1, 5, 700, { 204, 160, 108 }, "WoodPlanks", {
		at = { "functional.displays.fashion" },
		seg = { "fashion" },
		style = { "rustic" },
		words = "arara painel parede cabideiro roupa clothes wall rack",
		family = "clothes_rack",
	}, pieces)
end

do
	local pieces = {
		box("Top", 7.6, 0.25, 3.2, 0, 2.8, 0),
		box("LowShelf", 6.8, 0.2, 2.6, 0, 1.1, 0),
	}
	for i, p in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		table.insert(
			pieces,
			box(`Leg{i}`, 0.25, 2.7, 0.25, p[1] * 3.5, 1.35, p[2] * 1.35, DARK, "Metal")
		)
	end
	for i = 1, 4 do
		local x = -2.7 + (i - 1) * 1.8
		for k = 0, 2 do
			table.insert(
				pieces,
				box(
					`Shirt{i}{k}`,
					1.35,
					0.22,
					1.7,
					x,
					3.04 + k * 0.24,
					0.2,
					CLOTH[(i + k * 2 - 1) % 7 + 1],
					"Fabric"
				)
			)
		end
		table.insert(
			pieces,
			box(`Pants{i}`, 1.3, 0.6, 1.8, x, 1.5, 0, CLOTH[(i + 2) % 7 + 1], "Fabric")
		)
	end
	add("clothes_table", "store", 2, 1, 5, 700, { 232, 226, 216 }, "Wood", {
		at = { "functional.displays.fashion", "functional.displays.tables" },
		seg = { "fashion" },
		style = { "minimal" },
		words = "mesa roupa dobrada camiseta calca folded clothes table",
		family = "clothes_rack",
	}, pieces)
end

do
	local pieces = {
		box("Back", 7.6, 5, 0.2, 0, 2.5, -1.7),
		box("SideL", 0.2, 5, 2.4, -3.7, 2.5, -0.5),
		box("SideR", 0.2, 5, 2.4, 3.7, 2.5, -0.5),
		box("Bench", 5, 0.9, 1, 0, 0.45, 1.3, { 150, 84, 50 }, "Leather"),
	}
	for n = 0, 2 do
		local y = 1.3 + n * 1.25
		table.insert(
			pieces,
			box(`Shelf{n}`, 7.2, 0.14, 2, 0, y, -0.6, { 240, 238, 232 }, "SmoothPlastic")
		)
		table.insert(
			pieces,
			glow(box(`ShelfLight{n}`, 7, 0.06, 0.08, 0, y - 0.1, 0.35, { 255, 232, 196 }))
		)
		for k = 0, 3 do
			local c = CLOTH[(n * 3 + k) % 7 + 1]
			local x = -2.7 + k * 1.8
			table.insert(
				pieces,
				box(`ShoeL{n}{k}`, 0.4, 0.4, 1, x - 0.28, y + 0.27, -0.5, c, "Leather")
			)
			table.insert(
				pieces,
				box(`ShoeR{n}{k}`, 0.4, 0.4, 1, x + 0.28, y + 0.27, -0.5, c, "Leather")
			)
		end
	end
	add("shoe_wall", "store", 2, 1, 5, 650, { 62, 66, 76 }, "SmoothPlastic", {
		at = { "functional.displays.fashion", "functional.displays.shelves" },
		seg = { "fashion" },
		style = { "modern" },
		words = "sapatos tenis calcados parede iluminada shoe wall sneakers",
		family = "shoe_shelf",
	}, pieces)
end

add("fitting_room_modern", "store", 1, 1, 8, 900, { 226, 222, 214 }, "SmoothPlastic", {
	at = { "functional.displays.fashion" },
	seg = { "fashion" },
	style = { "modern" },
	words = "provador cabine cortina espelho fitting changing room",
	family = "fitting_room",
}, {
	box("Back", 3.9, 7.6, 0.2, 0, 3.8, -1.85),
	box("SideL", 0.2, 7.6, 3.7, -1.85, 3.8, 0, { 168, 120, 76 }, "WoodPlanks"),
	box("SideR", 0.2, 7.6, 3.7, 1.85, 3.8, 0, { 168, 120, 76 }, "WoodPlanks"),
	box("Header", 3.9, 0.4, 0.3, 0, 7.7, 1.75, DARK, "Metal"),
	box("Curtain", 1.3, 6.8, 0.14, -1.1, 4, 1.7, { 62, 84, 120 }, "Fabric"),
	box("MirrorFrame", 2, 4.2, 0.08, 0, 4, -1.7, DARK, "Metal"),
	{
		n = "Mirror",
		k = "box",
		s = { 1.8, 4, 0.05 },
		p = { 0, 4, -1.63 },
		c = { 210, 225, 235 },
		m = "Glass",
		Reflectance = 0.4,
	},
	glow(box("LightL", 0.1, 4, 0.06, -1.15, 4, -1.7, { 255, 240, 214 })),
	glow(box("LightR", 0.1, 4, 0.06, 1.15, 4, -1.7, { 255, 240, 214 })),
	box("Hook", 0.1, 0.2, 0.4, 1.6, 5.2, -0.8, STEEL, "Metal"),
})

-- Joalheria ---------------------------------------------------------------

-- Vitrine baixa: almofada com anéis, um busto com colar e relógios.
local function jewelCase(
	id: string,
	color: Rgb,
	material: string,
	trim: Rgb,
	cushion: Rgb,
	style: string,
	words: string
)
	local pieces = {
		box("Body", 7.5, 2.5, 3, 0, 1.45, 0),
		box("Kick", 7.1, 0.2, 2.6, 0, 0.1, 0, trim, "Metal"),
		box("Rim", 7.6, 0.14, 3.1, 0, 2.75, 0, trim, "Metal"),
		box("Velvet", 7.2, 0.1, 2.7, 0, 2.87, 0, cushion, "Fabric"),
		glass("GlassFront", 7.5, 1.1, 0.08, 0, 3.35, 1.48),
		glass("GlassBack", 7.5, 1.1, 0.08, 0, 3.35, -1.48),
		glass("GlassL", 0.08, 1.1, 2.9, -3.74, 3.35, 0),
		glass("GlassR", 0.08, 1.1, 2.9, 3.74, 3.35, 0),
		glass("GlassTop", 7.6, 0.08, 3.1, 0, 3.94, 0),
		glow(box("Light", 7.2, 0.06, 0.12, 0, 3.85, -1.35, { 255, 244, 214 })),
		box("Bust", 0.9, 0.7, 0.4, 0, 3.28, -0.4, { 236, 230, 220 }, "Fabric"),
		box("Necklace", 0.5, 0.35, 0.08, 0, 3.35, -0.16, GOLD, "Foil"),
		cyl("Pendant", 0.16, 0.2, 0, 3.12, -0.1, { 90, 180, 230 }, "Glass"),
	}
	for i = 0, 3 do
		local x = -3 + i * 0.6
		table.insert(pieces, cyl(`Ring{i}`, 0.3, 0.1, x, 2.98, 0.4, GOLD, "Foil"))
		table.insert(pieces, {
			n = `Gem{i}`,
			k = "ball",
			s = { 0.16, 0.16, 0.16 },
			p = { x, 3.1, 0.4 },
			c = ({ { 230, 240, 250 }, { 210, 40, 70 }, { 40, 120, 220 }, { 40, 170, 100 } })[i + 1],
			m = "Glass",
		})
	end
	for i = 0, 2 do
		local x = 1.5 + i * 0.75
		table.insert(
			pieces,
			box(`Strap{i}`, 0.24, 0.1, 1.1, x, 2.98, 0.3, { 84, 54, 36 }, "Leather")
		)
		table.insert(pieces, cyl(`Watch{i}`, 0.42, 0.14, x, 3.05, 0.3, STEEL, "Foil"))
	end
	add(id, "store", 2, 1, 3.6, 1_400, color, material, {
		at = { "functional.displays.tables" },
		seg = { "jewelry" },
		style = { style },
		words = words,
		family = "jewel_case",
	}, pieces)
end
jewelCase(
	"jewel_case_marble",
	{ 236, 233, 226 },
	"Marble",
	GOLD,
	{ 44, 62, 96 },
	"luxury",
	"vitrine joias marmore aneis colares relogios jewelry case marble"
)
jewelCase(
	"jewel_case_modern",
	{ 40, 42, 50 },
	"SmoothPlastic",
	STEEL,
	{ 232, 230, 226 },
	"modern",
	"vitrine joias moderna aneis colares relogios jewelry case modern"
)

add("jewel_tower", "store", 1, 1, 6.4, 700, { 52, 40, 36 }, "Wood", {
	at = { "functional.displays.tables" },
	seg = { "jewelry" },
	style = { "luxury" },
	words = "torre vitrine joias colar relogio vertical jewelry tower",
}, {
	box("Base", 3, 1.8, 3, 0, 0.9, 0),
	box("BaseTrim", 3.1, 0.14, 3.1, 0, 1.85, 0, GOLD, "Metal"),
	box("Roof", 3, 0.5, 3, 0, 6.15, 0),
	box("RoofTrim", 3.1, 0.12, 3.1, 0, 5.85, 0, GOLD, "Metal"),
	glass("GlassFront", 2.8, 3.9, 0.08, 0, 3.85, 1.4),
	glass("GlassBack", 2.8, 3.9, 0.08, 0, 3.85, -1.4),
	glass("GlassL", 0.08, 3.9, 2.8, -1.4, 3.85, 0),
	glass("GlassR", 0.08, 3.9, 2.8, 1.4, 3.85, 0),
	box("CushionLow", 2.5, 0.16, 2.5, 0, 2, 0, { 120, 20, 40 }, "Fabric"),
	box("ShelfHigh", 2.6, 0.1, 2.6, 0, 3.9, 0, GLASS, "Glass"),
	box("Bust", 0.9, 1.1, 0.5, 0, 2.65, 0, { 236, 230, 220 }, "Fabric"),
	box("Necklace", 0.55, 0.5, 0.08, 0, 2.8, 0.3, GOLD, "Foil"),
	cyl("WatchStand", 0.5, 0.5, -0.5, 4.2, 0, { 236, 230, 220 }, "Fabric"),
	cyl("Watch", 0.6, 0.16, -0.5, 4.5, 0, STEEL, "Foil"),
	cyl("CrownStand", 0.5, 0.4, 0.6, 4.15, 0, { 236, 230, 220 }, "Fabric"),
	cyl("Bracelet", 0.7, 0.16, 0.6, 4.4, 0, GOLD, "Foil"),
	glow(box("Light", 2.2, 0.06, 2.2, 0, 5.76, 0, { 255, 244, 214 })),
})

-- Eletrônicos -------------------------------------------------------------

do
	local pieces = {
		box("Top", 7.8, 0.3, 3.3, 0, 2.9, 0),
		box("LegL", 0.4, 2.75, 2.8, -3.4, 1.38, 0),
		box("LegR", 0.4, 2.75, 2.8, 3.4, 1.38, 0),
		box("Beam", 6.4, 0.5, 0.3, 0, 2.4, 0),
	}
	for i = 0, 3 do
		local x = -2.85 + i * 1.9
		table.insert(pieces, cyl(`Stand{i}`, 0.45, 0.35, x, 3.2, 0.5, STEEL, "Metal"))
		table.insert(
			pieces,
			tilt(box(`Phone{i}`, 0.55, 1, 0.08, x, 3.8, 0.5, DARK, "SmoothPlastic"), -0.3)
		)
		table.insert(
			pieces,
			glow(tilt(box(`PhoneView{i}`, 0.47, 0.88, 0.04, x, 3.81, 0.55, SCREEN), -0.3))
		)
		table.insert(
			pieces,
			box(`SpecCard{i}`, 0.6, 0.06, 0.4, x, 3.08, 1.3, WHITE, "SmoothPlastic")
		)
	end
	add("demo_table_wood", "store", 2, 1, 3.4, 1_100, { 206, 160, 106 }, "Wood", {
		at = { "functional.displays.tables" },
		seg = { "electronics" },
		style = { "minimal" },
		words = "mesa celular demonstracao smartphone madeira phone demo table",
		family = "demo_table",
	}, pieces)
end

do
	local pieces = {
		box("Top", 7.8, 0.25, 3.3, 0, 2.85, 0),
		box("Body", 7, 2.6, 1.6, 0, 1.4, -0.5, { 60, 64, 74 }, "Metal"),
		glow(box("Strip", 7.6, 0.08, 0.08, 0, 2.68, 1.5, { 90, 200, 255 })),
	}
	for i = 0, 2 do
		local x = -2.5 + i * 2.5
		table.insert(pieces, box(`MonitorBase{i}`, 0.8, 0.08, 0.6, x, 3.02, -0.5, STEEL, "Metal"))
		table.insert(pieces, box(`MonitorStem{i}`, 0.16, 0.5, 0.16, x, 3.25, -0.55, STEEL, "Metal"))
		table.insert(
			pieces,
			box(`Monitor{i}`, 1.9, 1.15, 0.12, x, 4.05, -0.5, DARK, "SmoothPlastic")
		)
		table.insert(pieces, glow(box(`MonitorView{i}`, 1.75, 1, 0.04, x, 4.05, -0.42, SCREEN)))
		table.insert(pieces, box(`Keyboard{i}`, 1.3, 0.08, 0.45, x - 0.15, 3.02, 0.5, WHITE))
		table.insert(pieces, box(`Mouse{i}`, 0.22, 0.1, 0.35, x + 0.8, 3.03, 0.5, WHITE))
	end
	add("demo_table_computers", "store", 2, 1, 3.4, 1_100, { 236, 238, 242 }, "SmoothPlastic", {
		at = { "functional.displays.tables" },
		seg = { "electronics" },
		style = { "modern" },
		words = "mesa computador demonstracao monitor teclado computer demo table",
		family = "demo_table",
	}, pieces)
end

do
	local pieces = {
		box("Back", 7.6, 5.6, 0.2, 0, 2.8, -1.6),
		box("SideL", 0.2, 5.6, 3, -3.7, 2.8, -0.1),
		box("SideR", 0.2, 5.6, 3, 3.7, 2.8, -0.1),
		box("Header", 7.6, 0.7, 0.3, 0, 5.3, 1.2, { 30, 120, 220 }, "SmoothPlastic"),
		glow(box("HeaderLight", 7.2, 0.1, 0.1, 0, 4.9, 1.2, { 170, 220, 255 })),
		box("Kick", 7.2, 0.3, 2.8, 0, 0.15, -0.1, DARK, "Metal"),
	}
	for i, y in { 0.6, 1.75, 2.9, 4 } do
		table.insert(
			pieces,
			box(`Board{i}`, 7.2, 0.12, 2.5, 0, y, -0.2, { 226, 230, 236 }, "Metal")
		)
		table.insert(
			pieces,
			box(`PriceRail{i}`, 7.2, 0.2, 0.06, 0, y, 1.1, { 30, 120, 220 }, "SmoothPlastic")
		)
	end
	add("accessory_shelf", "store", 2, 1, 5.6, 230, { 62, 66, 76 }, "Metal", {
		at = { "functional.displays.shelves" },
		seg = { "electronics" },
		style = { "modern" },
		words = "acessorios eletronicos prateleira capa cabo fone accessory shelf",
	}, pieces)
end

add("repair_bench", "furniture", 2, 1, 5.4, 480, { 84, 92, 106 }, "Metal", {
	at = { "functional.counters.all" },
	seg = { "electronics" },
	style = { "industrial" },
	words = "assistencia tecnica conserto bancada solda celular repair bench",
}, {
	box("Top", 7.8, 0.2, 3.2, 0, 2.9, 0, { 206, 160, 106 }, "Wood"),
	box("DrawersL", 1.8, 2.7, 2.8, -2.8, 1.4, 0),
	box("DrawersR", 1.8, 2.7, 2.8, 2.8, 1.4, 0),
	box("ToolBoard", 7.6, 2.2, 0.14, 0, 4.2, -1.5, { 56, 62, 74 }, "Metal"),
	box("Mat", 2.8, 0.05, 1.8, 0, 3.03, 0.2, { 40, 110, 170 }, "Fabric"),
	box("OpenPhone", 0.6, 0.08, 1.1, -0.4, 3.1, 0.2, DARK, "SmoothPlastic"),
	box("PhoneBoard", 0.5, 0.08, 1, 0.5, 3.1, 0.2, { 50, 140, 80 }, "SmoothPlastic"),
	box("IronBase", 0.8, 0.5, 0.7, 2.2, 3.25, 0, { 40, 42, 48 }, "SmoothPlastic"),
	box("LampArm", 0.12, 1.5, 0.12, -2.4, 3.75, -0.4, STEEL, "Metal"),
	cyl("LampHead", 0.9, 0.2, -1.9, 4.5, -0.1, WHITE, "SmoothPlastic"),
	glow(cyl("LampRing", 0.7, 0.05, -1.9, 4.38, -0.1, { 255, 250, 236 })),
	box("DriverA", 0.12, 0.9, 0.1, -0.2, 4.3, -1.4, { 220, 60, 50 }, "SmoothPlastic"),
	box("DriverB", 0.12, 0.9, 0.1, 0.3, 4.3, -1.4, { 250, 200, 60 }, "SmoothPlastic"),
	box("Pliers", 0.3, 1, 0.1, 0.9, 4.3, -1.4, { 60, 130, 210 }, "SmoothPlastic"),
	box("PartsBin", 1.4, 0.5, 0.5, 2.8, 4, -1.2, { 60, 130, 210 }, "SmoothPlastic"),
	box("PartsBinB", 1.4, 0.5, 0.5, 2.8, 4.7, -1.2, { 220, 60, 50 }, "SmoothPlastic"),
})

-- Concessionária ----------------------------------------------------------

-- Cilindro deitado no eixo X (rodas, rolos).
local function wheel(
	n: string,
	w: number,
	h: number,
	x: number,
	y: number,
	z: number,
	c: Rgb
): Piece
	local p = cyl(n, w, h, x, y, z, c, "SmoothPlastic")
	p.r = { 0, 0, math.pi / 2 }
	return p
end

-- Carro das vagas e dos boxes. O servidor esconde tudo o que começa com "Car"
-- quando não há carro ali. Cabe em 5,6 x 9,6 (pegada de 2 x 3).
local function car(out: { Piece }, y: number, z: number, color: Rgb?)
	local function put(p: Piece)
		table.insert(out, p)
	end
	put(box("CarBody", 5.2, 1.1, 9.2, 0, y + 1.25, z, color, "SmoothPlastic"))
	put(box("CarSill", 5, 0.4, 5.2, 0, y + 0.6, z, DARK, "SmoothPlastic"))
	put(box("CarCabin", 4.5, 1.05, 4.4, 0, y + 2.3, z - 0.5, { 40, 52, 66 }, "Glass"))
	put(box("CarRoof", 4.3, 0.18, 3.9, 0, y + 2.9, z - 0.5, color, "SmoothPlastic"))
	put(box("CarHood", 4.8, 0.14, 2.3, 0, y + 1.86, z + 3.1, color, "SmoothPlastic"))
	put(box("CarBumperF", 5.3, 0.5, 0.3, 0, y + 0.85, z + 4.65, DARK, "SmoothPlastic"))
	put(box("CarBumperB", 5.3, 0.5, 0.3, 0, y + 0.85, z - 4.65, DARK, "SmoothPlastic"))
	for _, sx in { -1, 1 } do
		local side = if sx < 0 then "L" else "R"
		put(
			box(
				"CarLamp" .. side,
				1,
				0.35,
				0.1,
				sx * 1.9,
				y + 1.45,
				z + 4.63,
				WHITE,
				"SmoothPlastic"
			)
		)
		put(box("CarTail" .. side, 1, 0.3, 0.1, sx * 1.9, y + 1.45, z - 4.63, { 200, 36, 36 }))
		put(box("CarMirror" .. side, 0.35, 0.3, 0.3, sx * 2.6, y + 1.95, z + 1.3, color))
		for _, sz in { -1, 1 } do
			local n = `{side}{if sz < 0 then "B" else "F"}`
			put(
				wheel(
					"CarWheel" .. n,
					1.5,
					0.55,
					sx * 2.45,
					y + 0.75,
					z + sz * 2.95,
					{ 28, 28, 32 }
				)
			)
			put(wheel("CarRim" .. n, 0.85, 0.6, sx * 2.46, y + 0.75, z + sz * 2.95, STEEL))
		end
	end
end

do
	local function showcase(id: string, color: Rgb, floor: { Piece }, style: string, words: string)
		car(floor, 0.3, 0.3, nil)
		add(id, "store", 2, 3, 5, 2_400, color, "SmoothPlastic", {
			at = { "functional.automotive.all" },
			seg = { "dealership" },
			style = { style },
			words = "carro veiculo exposicao vitrine concessionaria car showcase " .. words,
			family = "car_showcase",
		}, floor)
	end
	showcase("car_showcase_premium", { 168, 30, 42 }, {
		box("Base", 8, 0.3, 12, 0, 0.15, 0, { 28, 30, 38 }, "Marble"),
		box("EdgeF", 8, 0.1, 0.14, 0, 0.34, 5.9, GOLD, "Metal"),
		box("EdgeB", 8, 0.1, 0.14, 0, 0.34, -5.9, GOLD, "Metal"),
		box("EdgeL", 0.14, 0.1, 11.7, -3.9, 0.34, 0, GOLD, "Metal"),
		box("EdgeR", 0.14, 0.1, 11.7, 3.9, 0.34, 0, GOLD, "Metal"),
		glow(box("LightL", 0.12, 0.06, 9.6, -3.4, 0.33, 0.3, { 255, 236, 200 })),
		glow(box("LightR", 0.12, 0.06, 9.6, 3.4, 0.33, 0.3, { 255, 236, 200 })),
		box("Post", 0.24, 2.6, 0.24, 2.7, 1.6, 5.5, GOLD, "Metal"),
		box("Sign", 2.3, 1.2, 0.14, 2.7, 3.5, 5.5, { 28, 30, 38 }, "SmoothPlastic"),
	}, "luxury", "luxo premium marmore luxury")
	showcase("car_showcase_lot", { 236, 190, 52 }, {
		box("Base", 8, 0.2, 12, 0, 0.1, 0, { 96, 98, 104 }, "Concrete"),
		box("LineL", 0.25, 0.06, 11.6, -3.75, 0.22, 0, WHITE, "SmoothPlastic"),
		box("LineR", 0.25, 0.06, 11.6, 3.75, 0.22, 0, WHITE, "SmoothPlastic"),
		box("LineB", 7.75, 0.06, 0.25, 0, 0.22, -5.7, WHITE, "SmoothPlastic"),
		box("Stop", 4.6, 0.35, 0.4, 0, 0.35, -5.1, { 240, 200, 60 }, "Concrete"),
		box("Post", 0.2, 2.8, 0.2, 2.7, 1.5, 5.5, STEEL_DARK, "Metal"),
		box("Sign", 2.3, 1.2, 0.12, 2.7, 3.5, 5.5, WHITE, "SmoothPlastic"),
	}, "industrial", "patio seminovos usados lot used")
end

add("dealer_desk", "furniture", 2, 2, 4.2, 720, { 206, 210, 216 }, "SmoothPlastic", {
	at = { "furniture.tables.work" },
	seg = { "dealership", "office" },
	style = { "modern" },
	words = "mesa vendas vendedor contrato negociacao cadeira sales desk",
}, {
	box("Top", 6.6, 0.2, 2.8, 0, 2.9, -0.4),
	box("PanelL", 0.3, 2.8, 2.4, -3, 1.4, -0.4, DARK, "Metal"),
	box("PanelR", 0.3, 2.8, 2.4, 3, 1.4, -0.4, DARK, "Metal"),
	box("Front", 5.7, 1.6, 0.14, 0, 2, 0.7, { 30, 74, 140 }, "SmoothPlastic"),
	box("ScreenStand", 0.9, 0.08, 0.6, -1.7, 3.05, -0.6, DARK, "Metal"),
	box("ScreenNeck", 0.14, 0.5, 0.14, -1.7, 3.3, -0.6, DARK, "Metal"),
	box("Monitor", 1.8, 1, 0.12, -1.7, 3.68, -0.6, DARK, "SmoothPlastic"),
	glow(box("OperatorView", 1.6, 0.8, 0.04, -1.7, 3.68, -0.68, SCREEN)),
	box("Keyboard", 1.4, 0.07, 0.5, -1.7, 3.04, -1.3, { 60, 64, 72 }),
	box("Contract", 0.9, 0.04, 1.2, 1, 3.02, -0.2, WHITE),
	box("Pen", 0.08, 0.06, 0.7, 1.7, 3.03, -0.2, { 30, 74, 140 }),
	box("ToyCarBody", 1.1, 0.25, 0.5, 2.3, 3.2, -1.1, { 200, 40, 40 }),
	box("ToyCarTop", 0.6, 0.2, 0.44, 2.3, 3.42, -1.1, { 60, 72, 88 }),
	box("SeatStaff", 1.6, 0.3, 1.5, 0, 1.7, -2.9, DARK, "Fabric"),
	box("BackStaff", 1.6, 1.9, 0.25, 0, 2.9, -3.6, DARK, "Fabric"),
	box("StemStaff", 0.3, 1.5, 0.3, 0, 0.8, -2.9, STEEL, "Metal"),
	box("SeatGuestL", 1.5, 0.3, 1.4, -1.5, 1.6, 2.4, { 30, 74, 140 }, "Fabric"),
	box("BackGuestL", 1.5, 1.6, 0.22, -1.5, 2.6, 3.1, { 30, 74, 140 }, "Fabric"),
	box("LegGuestL", 1, 1.4, 1, -1.5, 0.75, 2.4, STEEL_DARK, "Metal"),
	box("SeatGuestR", 1.5, 0.3, 1.4, 1.5, 1.6, 2.4, { 30, 74, 140 }, "Fabric"),
	box("BackGuestR", 1.5, 1.6, 0.22, 1.5, 2.6, 3.1, { 30, 74, 140 }, "Fabric"),
	box("LegGuestR", 1, 1.4, 1, 1.5, 0.75, 2.4, STEEL_DARK, "Metal"),
})

add(
	"car_color_wall",
	"furniture",
	2,
	1,
	5.6,
	380,
	{ 44, 48, 58 },
	"SmoothPlastic",
	{
		at = { "functional.automotive.all" },
		seg = { "dealership" },
		style = { "modern" },
		words = "amostra cores pintura rodas painel carro color samples wall",
	},
	(function()
		local pieces = {
			box("Panel", 7.4, 5.2, 0.4, 0, 2.9, -1.4),
			box("Foot", 7.4, 0.3, 1.8, 0, 0.15, -0.9, DARK, "Metal"),
			box("Ledge", 7, 0.14, 0.9, 0, 1.5, -0.8, STEEL, "Metal"),
		}
		for i, c in
			{
				{ 200, 40, 44 },
				{ 236, 190, 52 },
				{ 40, 104, 190 },
				{ 30, 120, 84 },
				{ 236, 238, 242 },
				{ 30, 32, 38 },
			} :: { Rgb }
		do
			local x = -2.9 + (i - 1) * 1.16
			table.insert(
				pieces,
				box(`Sample{i}`, 0.95, 1.3, 0.16, x, 4.3, -1.12, c, "SmoothPlastic")
			)
		end
		for i = 1, 3 do
			local p = cyl(`Rim{i}`, 1.3, 0.3, -2.3 + (i - 1) * 2.3, 2.35, -0.95, STEEL, "Metal")
			p.r = { math.pi / 2, 0, 0 }
			table.insert(pieces, p)
			local hub = cyl(`Hub{i}`, 0.5, 0.36, -2.3 + (i - 1) * 2.3, 2.35, -0.95, DARK, "Metal")
			hub.r = { math.pi / 2, 0, 0 }
			table.insert(pieces, hub)
		end
		return pieces
	end)()
)

-- Oficina -----------------------------------------------------------------

do
	local function bay(
		id: string,
		color: Rgb,
		lift: { Piece },
		y: number,
		style: string,
		words: string
	)
		car(lift, y, 0, { 60, 110, 180 })
		add(id, "store", 2, 3, 6, 3_200, color, "Metal", {
			at = { "functional.automotive.all" },
			seg = { "workshop" },
			style = { style },
			words = "oficina box elevador carro conserto mecanico service bay lift " .. words,
			family = "service_bay",
		}, lift)
	end
	-- Elevador de tesoura: baixo, sem colunas.
	bay("service_bay_scissor", { 46, 120, 200 }, {
		box("Base", 8, 0.2, 12, 0, 0.1, 0, { 78, 82, 90 }, "Concrete"),
		box("HazardL", 0.3, 0.04, 11.4, -3.7, 0.22, 0, { 244, 200, 40 }, "SmoothPlastic"),
		box("HazardR", 0.3, 0.04, 11.4, 3.7, 0.22, 0, { 244, 200, 40 }, "SmoothPlastic"),
		box("RampL", 1.3, 0.25, 8.6, -1.7, 1.55, 0),
		box("RampR", 1.3, 0.25, 8.6, 1.7, 1.55, 0),
		box("FootL", 1.2, 0.2, 6, -1.7, 0.3, 0, DARK, "Metal"),
		box("FootR", 1.2, 0.2, 6, 1.7, 0.3, 0, DARK, "Metal"),
		tilt(box("ScissorLA", 0.25, 0.3, 4.6, -1.7, 0.92, 0, STEEL, "Metal"), 0.24),
		tilt(box("ScissorLB", 0.25, 0.3, 4.6, -1.3, 0.92, 0, STEEL, "Metal"), -0.24),
		tilt(box("ScissorRA", 0.25, 0.3, 4.6, 1.7, 0.92, 0, STEEL, "Metal"), 0.24),
		tilt(box("ScissorRB", 0.25, 0.3, 4.6, 1.3, 0.92, 0, STEEL, "Metal"), -0.24),
		box("Console", 0.7, 2.6, 0.6, 3.4, 1.5, -5.4, DARK, "Metal"),
		glow(box("ConsoleGreen", 0.25, 0.25, 0.06, 3.4, 2.5, -5.08, GREEN)),
		box("Post", 0.2, 4, 0.2, -2.7, 2.2, 5.6, DARK, "Metal"),
		box("Sign", 2.4, 1.2, 0.12, -2.7, 4.8, 5.6, WHITE, "SmoothPlastic"),
	}, 1.4, "modern", "tesoura pantografico scissor")
	-- Estética e lavagem: piso de grelha, pórtico com escovas.
	bay("service_bay_wash", { 40, 168, 190 }, {
		box("Base", 8, 0.2, 12, 0, 0.1, 0, { 150, 160, 168 }, "Concrete"),
		box("DrainL", 1, 0.05, 10.6, -1.9, 0.23, 0, DARK, "DiamondPlate"),
		box("DrainR", 1, 0.05, 10.6, 1.9, 0.23, 0, DARK, "DiamondPlate"),
		box("GateL", 0.7, 5, 1, -3.6, 2.7, -2.6),
		box("GateR", 0.7, 5, 1, 3.6, 2.7, -2.6),
		box("GateTop", 7.9, 0.7, 1, 0, 5.5, -2.6),
		cyl("BrushL", 0.7, 3.6, -3, 2.3, -1.8, { 60, 140, 230 }, "Fabric"),
		cyl("BrushR", 0.7, 3.6, 3, 2.3, -1.8, { 60, 140, 230 }, "Fabric"),
		glow(box("GateLight", 6.4, 0.14, 0.1, 0, 5.3, -2.06, { 150, 230, 255 })),
		cyl("Bucket", 0.9, 0.8, -3.3, 0.6, 3.6, { 230, 70, 60 }, "SmoothPlastic"),
		box("Hose", 0.5, 1.2, 1.2, 3.5, 2.4, -3.75, { 230, 180, 50 }, "SmoothPlastic"),
		box("Post", 0.2, 4, 0.2, -2.7, 2.2, 5.6, STEEL_DARK, "Metal"),
		box("Sign", 2.4, 1.2, 0.12, -2.7, 4.8, 5.6, WHITE, "SmoothPlastic"),
	}, 0.2, "modern", "lavagem estetica lava rapido car wash")
end

do
	-- Estante de autopeças: vende avulso o que a oficina também usa.
	local pieces = {
		box("Back", 7.6, 5.3, 0.15, 0, 2.75, -1.5, { 200, 52, 46 }, "Metal"),
		box("SideL", 0.25, 5.4, 3, -3.75, 2.7, 0),
		box("SideR", 0.25, 5.4, 3, 3.75, 2.7, 0),
		box("Header", 7.75, 0.6, 0.3, 0, 5.3, 1.35, { 200, 52, 46 }, "SmoothPlastic"),
	}
	for i, y in { 0.4, 2, 3.6 } do
		table.insert(pieces, box(`Board{i}`, 7.25, 0.2, 2.8, 0, y, 0, STEEL_DARK, "DiamondPlate"))
	end
	add("parts_shelf", "store", 2, 1, 5.6, 230, { 52, 56, 64 }, "Metal", {
		at = { "functional.displays.shelves", "functional.automotive.all" },
		seg = { "workshop" },
		style = { "industrial" },
		words = "autopecas oleo filtro pneu bateria estante pecas auto parts shelf",
	}, pieces)
end

add("mechanic_bench", "furniture", 2, 1, 6, 520, { 190, 44, 40 }, "Metal", {
	at = { "functional.automotive.all", "vehicles.workshop.all" },
	seg = { "workshop" },
	style = { "industrial" },
	words = "bancada ferramentas morsa mecanico oficina workbench vise",
}, {
	box("Top", 7.8, 0.3, 3.2, 0, 3, 0, { 150, 110, 70 }, "WoodPlanks"),
	box("CabinetL", 2.4, 2.8, 2.8, -2.6, 1.45, 0),
	box("CabinetR", 2.4, 2.8, 2.8, 2.6, 1.45, 0),
	box("DrawerL1", 2.1, 0.1, 0.1, -2.6, 2.3, 1.43, STEEL, "Metal"),
	box("DrawerL2", 2.1, 0.1, 0.1, -2.6, 1.5, 1.43, STEEL, "Metal"),
	box("DrawerR1", 2.1, 0.1, 0.1, 2.6, 2.3, 1.43, STEEL, "Metal"),
	box("DrawerR2", 2.1, 0.1, 0.1, 2.6, 1.5, 1.43, STEEL, "Metal"),
	box("ToolBoard", 7.6, 2.6, 0.15, 0, 4.6, -1.5, { 60, 66, 76 }, "Metal"),
	box("ViseBase", 1, 0.5, 0.9, -2.9, 3.4, 0.9, { 40, 90, 160 }, "Metal"),
	box("ViseJaw", 1, 0.5, 0.3, -2.9, 3.85, 1.1, STEEL, "Metal"),
	box("WrenchA", 0.2, 1.6, 0.1, -2.8, 4.7, -1.38, STEEL, "Metal"),
	box("WrenchB", 0.2, 1.3, 0.1, -2.2, 4.8, -1.38, STEEL, "Metal"),
	box("WrenchC", 0.2, 1, 0.1, -1.6, 4.9, -1.38, STEEL, "Metal"),
	box("HammerHandle", 0.16, 1.4, 0.1, -0.5, 4.6, -1.38, { 170, 110, 60 }, "Wood"),
	box("HammerHead", 0.8, 0.35, 0.2, -0.5, 5.3, -1.34, DARK, "Metal"),
	box("DrillBody", 1, 0.4, 0.3, 1.2, 5, -1.3, { 244, 196, 48 }, "SmoothPlastic"),
	box("DrillGrip", 0.35, 0.8, 0.3, 1.5, 4.5, -1.3, DARK, "SmoothPlastic"),
	cyl("OilCan", 0.7, 0.9, 0.9, 3.6, 0.3, { 40, 130, 80 }, "Metal"),
	box("PartsTray", 1.8, 0.2, 1, 2.6, 3.25, 0.6, STEEL, "Metal"),
})

add("tire_balancer", "furniture", 1, 1, 5, 640, { 44, 104, 184 }, "Metal", {
	at = { "functional.automotive.all", "vehicles.workshop.all" },
	seg = { "workshop" },
	style = { "industrial" },
	words = "balanceadora pneu roda alinhamento maquina tire wheel balancer",
}, {
	box("Body", 2.6, 2.6, 2, -0.3, 1.35, -0.6),
	box("Tray", 2.6, 0.2, 2, -0.3, 2.75, -0.6, DARK, "Metal"),
	box("Arm", 0.3, 1.7, 0.3, -1.2, 3.6, -1.2, DARK, "Metal"),
	box("Display", 1.5, 0.8, 0.2, -0.8, 4.4, -1.2, DARK, "SmoothPlastic"),
	glow(box("Digits", 1.2, 0.45, 0.04, -0.8, 4.4, -1.08, { 255, 90, 60 })),
	(function(): Piece
		local p = cyl("Tire", 2.2, 0.8, 0.4, 2, 0.9, { 28, 28, 32 }, "SmoothPlastic")
		p.r = { math.pi / 2, 0, 0 }
		return p
	end)(),
	(function(): Piece
		local p = cyl("TireRim", 1.2, 0.9, 0.4, 2, 0.9, STEEL, "Metal")
		p.r = { math.pi / 2, 0, 0 }
		return p
	end)(),
})

add("car_scanner", "furniture", 1, 1, 4.8, 460, { 52, 58, 70 }, "Metal", {
	at = { "functional.automotive.all", "vehicles.workshop.all" },
	seg = { "workshop" },
	style = { "modern" },
	words = "scanner diagnostico computador carro oficina diagnostic",
}, {
	box("Cart", 2.4, 2.4, 1.8, 0, 1.6, -0.2),
	box("DrawerLine1", 2, 0.08, 0.08, 0, 2.2, 0.74, STEEL, "Metal"),
	box("DrawerLine2", 2, 0.08, 0.08, 0, 1.5, 0.74, STEEL, "Metal"),
	box("WheelsF", 2.2, 0.4, 0.4, 0, 0.2, 0.5, DARK),
	box("WheelsB", 2.2, 0.4, 0.4, 0, 0.2, -0.9, DARK),
	box("Top", 2.6, 0.16, 2, 0, 2.88, -0.2, STEEL, "Metal"),
	box("Neck", 0.2, 0.7, 0.2, 0, 3.3, -0.6, DARK, "Metal"),
	box("Monitor", 2.2, 1.2, 0.16, 0, 4.1, -0.6, DARK, "SmoothPlastic"),
	glow(box("Screen", 2, 1, 0.04, 0, 4.1, -0.5, { 30, 70, 110 })),
	glow(box("WaveA", 1.4, 0.08, 0.03, 0, 4.25, -0.47, GREEN)),
	glow(box("WaveB", 0.9, 0.08, 0.03, -0.2, 3.95, -0.47, { 255, 200, 70 })),
	box("Plug", 0.5, 0.2, 0.6, 0.7, 3.05, 0.3, { 244, 196, 48 }),
})

-- Hotel -------------------------------------------------------------------

-- Cama com a cabeceira em -Z. O servidor usa "Bed" (arrumar) e "Sign" (estado).
local function bed(out: { Piece }, n: string, x: number, w: number, back: number, blanket: Rgb?)
	table.insert(out, box("Frame" .. n, w, 0.5, 7.2, x, 0.4, back + 3.8, { 92, 62, 42 }, "Wood"))
	table.insert(out, box("Bed" .. n, w - 0.3, 0.8, 6.9, x, 1.05, back + 3.8, WHITE, "Fabric"))
	table.insert(
		out,
		box("Blanket" .. n, w - 0.1, 0.22, 4.2, x, 1.5, back + 5.1, blanket, "Fabric")
	)
	table.insert(
		out,
		box("Pillow" .. n, w - 0.9, 0.4, 1.2, x, 1.62, back + 1.1, { 250, 250, 252 }, "Fabric")
	)
end

local function room(
	id: string,
	w: number,
	d: number,
	price: number,
	color: Rgb,
	family: string,
	style: string,
	words: string,
	pieces: { Piece }
)
	add(id, "store", w, d, 5, price, color, "Fabric", {
		at = { "functional.hotel.all" },
		seg = { "hotel" },
		style = { style },
		words = "quarto hotel cama hospede room bed guest " .. words,
		family = family,
	}, pieces)
end

do
	local pieces = {
		box("Rug", 7.6, 0.1, 11.6, 0, 0.05, 0, { 196, 168, 136 }, "WoodPlanks"),
		box("Headboard", 7.4, 3.4, 0.3, 0, 1.8, -5.7, { 120, 82, 54 }, "WoodPlanks"),
		box("Nightstand", 1.5, 1.5, 1.4, 2.9, 0.85, -4.8, { 92, 62, 42 }, "Wood"),
		cyl("LampBase", 0.3, 0.7, 2.9, 1.95, -4.8, GOLD, "Metal"),
		glow(cyl("LampShade", 0.8, 0.6, 2.9, 2.55, -4.8, { 255, 232, 190 })),
		box("Chair", 1.7, 0.4, 1.6, 2.7, 1.3, 3.9, { 60, 110, 96 }, "Fabric"),
		box("ChairBack", 1.7, 1.7, 0.3, 2.7, 2.2, 4.6, { 60, 110, 96 }, "Fabric"),
		box("ChairLegs", 1.3, 1, 1.2, 2.7, 0.6, 3.9, { 92, 62, 42 }, "Wood"),
		box("Sign", 2, 0.8, 0.12, 0, 4.1, -5.55, { 250, 246, 236 }, "SmoothPlastic"),
	}
	bed(pieces, "", -0.9, 4.2, -5.5, nil)
	room(
		"hotel_room_single_wood",
		2,
		3,
		2_200,
		{ 60, 110, 96 },
		"hotel_room_single",
		"rustic",
		"solteiro madeira single wood",
		pieces
	)
end

do
	local pieces = {
		box("Rug", 11.6, 0.1, 11.6, 0, 0.05, 0, { 210, 212, 218 }, "Carpet"),
		box("Headboard", 11.4, 3.2, 0.3, 0, 1.7, -5.7, { 46, 50, 60 }, "Fabric"),
		glow(box("HeadLight", 11, 0.1, 0.1, 0, 3.4, -5.62, { 255, 226, 180 })),
		box("NightstandL", 1.6, 1.3, 1.4, -4.9, 0.75, -4.8, { 46, 50, 60 }, "SmoothPlastic"),
		box("NightstandR", 1.6, 1.3, 1.4, 4.9, 0.75, -4.8, { 46, 50, 60 }, "SmoothPlastic"),
		glow(cyl("LampL", 0.6, 0.8, -4.9, 1.85, -4.8, { 255, 232, 190 })),
		glow(cyl("LampR", 0.6, 0.8, 4.9, 1.85, -4.8, { 255, 232, 190 })),
		box("DeskTop", 1.8, 0.2, 4.4, 4.8, 2.4, 1.6, { 190, 150, 108 }, "Wood"),
		box("DeskLegs", 1.4, 2.2, 0.2, 4.8, 1.2, 3.6, DARK, "Metal"),
		box("DeskLegsB", 1.4, 2.2, 0.2, 4.8, 1.2, -0.4, DARK, "Metal"),
		box("TV", 0.14, 1.7, 3, 5.7, 3.6, 1.6, DARK, "SmoothPlastic"),
		box("Sign", 2, 0.8, 0.12, 0, 4.1, -5.55, { 46, 50, 60 }, "SmoothPlastic"),
	}
	bed(pieces, "", 0, 6.4, -5.5, nil)
	room(
		"hotel_room_double_modern",
		3,
		3,
		3_200,
		{ 44, 98, 150 },
		"hotel_room_double",
		"modern",
		"casal duplo moderno double modern",
		pieces
	)
end

do
	local pieces = {
		box("Rug", 15.6, 0.1, 15.6, 0, 0.05, 0, { 236, 230, 218 }, "Marble"),
		box("RugBed", 11, 0.06, 9, 0, 0.13, -2.4, { 120, 34, 44 }, "Carpet"),
		box("Headboard", 13.4, 4, 0.4, 0, 2.1, -7.65, { 120, 34, 44 }, "Fabric"),
		box("HeadTrim", 13.6, 0.2, 0.5, 0, 4.2, -7.6, GOLD, "Metal"),
		box("Nightstand", 1.5, 1.5, 1.4, 0, 0.85, -6.7, { 74, 46, 34 }, "Wood"),
		glow(cyl("Lamp", 0.7, 0.9, 0, 2.1, -6.7, { 255, 228, 180 })),
		box("SofaSeat", 6, 0.9, 2.2, -3.8, 0.9, 5.4, { 196, 170, 120 }, "Fabric"),
		box("SofaBack", 6, 1.5, 0.6, -3.8, 1.8, 6.5, { 196, 170, 120 }, "Fabric"),
		box("SofaArmL", 0.6, 1.3, 2.2, -6.9, 1.2, 5.4, { 196, 170, 120 }, "Fabric"),
		box("SofaArmR", 0.6, 1.3, 2.2, -0.7, 1.2, 5.4, { 196, 170, 120 }, "Fabric"),
		box("CoffeeTable", 2.6, 0.15, 1.3, -3.8, 1.2, 3.2, { 236, 236, 238 }, "Marble"),
		box("CoffeeLegs", 1.8, 1, 0.7, -3.8, 0.65, 3.2, GOLD, "Metal"),
		box("Minibar", 2, 2.6, 1.8, 6.4, 1.45, 4.6, { 74, 46, 34 }, "Wood"),
		cyl("BottleA", 0.3, 0.9, 6, 3.2, 4.6, { 40, 110, 70 }, "Glass"),
		cyl("BottleB", 0.3, 0.8, 6.6, 3.15, 4.6, { 150, 40, 50 }, "Glass"),
		box("Sign", 2.2, 0.8, 0.12, 0, 4.75, -7.5, { 74, 46, 34 }, "SmoothPlastic"),
	}
	bed(pieces, "", -3.6, 5.4, -7.3, nil)
	bed(pieces, "2", 3.6, 5.4, -7.3, nil)
	room(
		"hotel_suite_royal",
		4,
		4,
		5_600,
		{ 150, 44, 54 },
		"hotel_suite",
		"luxury",
		"suite familia luxo real royal suite",
		pieces
	)
end

add(
	"hotel_reception",
	"furniture",
	3,
	1,
	6.4,
	1_450,
	{ 112, 70, 44 },
	"WoodPlanks",
	{
		at = { "functional.hotel.all" },
		seg = { "hotel" },
		style = { "luxury" },
		words = "recepcao hotel balcao chaves sino front desk keys bell",
	},
	(function()
		local pieces = {
			box("Body", 11.4, 3, 1.4, 0, 1.6, 0.9),
			box("Top", 11.8, 0.22, 1.9, 0, 3.2, 0.9, { 240, 236, 228 }, "Marble"),
			box("Kick", 11, 0.2, 1.1, 0, 0.1, 0.9, DARK, "Metal"),
			box("TrimGold", 11.5, 0.12, 0.08, 0, 2.7, 1.64, GOLD, "Metal"),
			box("KeyWall", 11.4, 3.2, 0.25, 0, 4.6, -1.7, { 74, 46, 34 }, "Wood"),
			box("WallBase", 11.4, 3, 0.25, 0, 1.5, -1.7, { 74, 46, 34 }, "Wood"),
			cyl("Bell", 0.5, 0.3, 2, 3.46, 1.2, GOLD, "Metal"),
			box("GuestBook", 1.1, 0.12, 0.8, -1.4, 3.37, 1.1, { 120, 34, 44 }, "Fabric"),
			box("MonitorNeck", 0.14, 0.4, 0.14, -3.6, 3.5, 0.6, DARK, "Metal"),
			box("Monitor", 1.5, 0.9, 0.12, -3.6, 4.1, 0.6, DARK, "SmoothPlastic"),
			glow(box("OperatorView", 1.3, 0.7, 0.04, -3.6, 4.1, 0.52, SCREEN)),
			cyl("Vase", 0.6, 0.7, 4.6, 3.65, 0.9, { 240, 240, 244 }, "SmoothPlastic"),
			box("Flowers", 0.9, 0.8, 0.9, 4.6, 4.3, 0.9, { 226, 110, 140 }, "Grass"),
		}
		for i = 1, 12 do
			local x = -4.6 + ((i - 1) % 6) * 1.84
			local y = if i <= 6 then 5.4 else 4.2
			table.insert(
				pieces,
				box(`KeySlot{i}`, 1.4, 0.9, 0.06, x, y, -1.54, { 50, 30, 22 }, "Wood")
			)
			if i % 3 ~= 0 then
				table.insert(pieces, box(`Key{i}`, 0.2, 0.5, 0.06, x, y, -1.48, GOLD, "Metal"))
			end
		end
		return pieces
	end)()
)

add("housekeeping_cart", "furniture", 1, 1, 4.6, 340, { 232, 228, 218 }, "SmoothPlastic", {
	at = { "functional.hotel.all", "functional.cleaning.all" },
	seg = { "hotel" },
	words = "camareira limpeza carrinho toalhas governanca housekeeping towels",
}, {
	box("FrameBottom", 3, 0.2, 2, 0, 0.6, 0, STEEL_DARK, "Metal"),
	box("WheelsF", 2.8, 0.45, 0.4, 0, 0.25, 0.7, DARK),
	box("WheelsB", 2.8, 0.45, 0.4, 0, 0.25, -0.7, DARK),
	box("Cabinet", 1.9, 2.2, 1.9, -0.5, 1.8, 0),
	box("Top", 3, 0.15, 2, 0, 3, 0, STEEL, "Metal"),
	box("LinenBag", 0.9, 2.2, 1.8, 1, 1.85, 0, { 60, 110, 170 }, "Fabric"),
	box("TowelsA", 1.1, 0.7, 1.2, -0.8, 3.43, 0, WHITE, "Fabric"),
	box("TowelsB", 1, 0.5, 1.1, -0.8, 4, 0, { 150, 200, 230 }, "Fabric"),
	cyl("SprayA", 0.35, 0.8, 0.4, 3.5, 0.3, { 60, 170, 220 }, "SmoothPlastic"),
	cyl("SprayB", 0.35, 0.8, 0.9, 3.5, -0.3, { 240, 130, 60 }, "SmoothPlastic"),
	box("Handle", 0.15, 0.15, 1.9, 1.6, 3.6, 0, DARK, "Metal"),
})

-- Escritório --------------------------------------------------------------

-- Salas para alugar a empresas (Store.MALL_UNITS e MallLogic.OFFICE_TENANTS).
do
	local function office(
		id: string,
		cells: number,
		price: number,
		color: Rgb,
		words: string,
		extra: { Piece }
	)
		local half = cells * 2
		local pieces = {
			box("Base", half * 2, 0.15, half * 2, 0, 0.08, 0, { 120, 128, 140 }, "Carpet"),
			box("Back", half * 2, 7.6, 0.3, 0, 3.9, -half + 0.15),
			box("SideL", 0.3, 7.6, half * 2, -half + 0.15, 3.9, 0),
			box("SideR", 0.3, 7.6, half * 2, half - 0.15, 3.9, 0),
			box("Fascia", half * 2, 1.2, 0.3, 0, 7.1, half - 0.15, DARK, "Metal"),
			box(
				"Sign",
				half * 1.5,
				0.9,
				0.1,
				0,
				7.1,
				half - 0.05,
				{ 244, 246, 250 },
				"SmoothPlastic"
			),
		}
		-- Frente de vidro com vão de 4 para entrar.
		local paneW = half - 2.3
		for _, sx in { -1, 1 } do
			local side = if sx < 0 then "L" else "R"
			local x = sx * (2 + paneW / 2)
			table.insert(pieces, glass("Glass" .. side, paneW, 6.2, 0.12, x, 3.3, half - 0.2))
			table.insert(
				pieces,
				box("Jamb" .. side, 0.2, 6.4, 0.3, sx * 2, 3.3, half - 0.2, DARK, "Metal")
			)
		end
		for _, p in extra do
			table.insert(pieces, p)
		end
		add(id, "store", cells, cells, 8, price, color, "SmoothPlastic", {
			at = { "functional.office.all" },
			seg = { "office" },
			style = { "modern" },
			words = "escritorio sala comercial aluguel empresa coworking office rent " .. words,
		}, pieces)
	end
	office("office_room", 3, 4_000, { 226, 230, 236 }, "sala reuniao grande", {
		box("DeskL", 2, 0.18, 4.6, -4.5, 2.9, -2.4, { 206, 160, 106 }, "Wood"),
		box("DeskLegL", 1.6, 2.8, 0.2, -4.5, 1.5, -0.3, DARK, "Metal"),
		box("DeskLegLB", 1.6, 2.8, 0.2, -4.5, 1.5, -4.5, DARK, "Metal"),
		box("ScreenL", 0.14, 1.1, 2, -5.1, 3.8, -2.4, DARK, "SmoothPlastic"),
		glow(box("ViewL", 0.04, 0.9, 1.8, -5.01, 3.8, -2.4, SCREEN)),
		box("DeskR", 2, 0.18, 4.6, 4.5, 2.9, -2.4, { 206, 160, 106 }, "Wood"),
		box("DeskLegR", 1.6, 2.8, 0.2, 4.5, 1.5, -0.3, DARK, "Metal"),
		box("DeskLegRB", 1.6, 2.8, 0.2, 4.5, 1.5, -4.5, DARK, "Metal"),
		box("ScreenR", 0.14, 1.1, 2, 5.1, 3.8, -2.4, DARK, "SmoothPlastic"),
		glow(box("ViewR", 0.04, 0.9, 1.8, 5.01, 3.8, -2.4, SCREEN)),
		box("Board", 4, 2.2, 0.1, 0, 4.6, -5.6, WHITE, "SmoothPlastic"),
		box("BoardNote", 1.2, 0.8, 0.06, -0.9, 4.9, -5.53, { 250, 214, 90 }, "SmoothPlastic"),
	})
	office("office_booth", 2, 1_800, { 206, 214, 226 }, "cabine pequena booth small", {
		box("Desk", 5, 0.18, 1.8, 0, 2.9, -2.6, { 206, 160, 106 }, "Wood"),
		box("DeskLegL", 0.2, 2.8, 1.5, -2.3, 1.5, -2.6, DARK, "Metal"),
		box("DeskLegR", 0.2, 2.8, 1.5, 2.3, 1.5, -2.6, DARK, "Metal"),
		box("Monitor", 2, 1.1, 0.14, 0, 3.8, -3.2, DARK, "SmoothPlastic"),
		glow(box("View", 1.8, 0.9, 0.04, 0, 3.8, -3.11, SCREEN)),
	})
end

add(
	"office_workstation",
	"furniture",
	2,
	2,
	5,
	760,
	{ 214, 218, 226 },
	"SmoothPlastic",
	{
		at = { "furniture.tables.work" },
		seg = { "office" },
		style = { "modern" },
		words = "estacao trabalho mesa quatro computador baia workstation cubicle",
	},
	(function()
		local pieces = {
			box("DividerX", 7.6, 4.2, 0.2, 0, 2.2, 0, { 84, 120, 168 }, "Fabric"),
			box("DividerZ", 0.2, 4.2, 7.6, 0, 2.2, 0, { 84, 120, 168 }, "Fabric"),
		}
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local n = `{if sx < 0 then "L" else "R"}{if sz < 0 then "B" else "F"}`
				local function put(p: Piece)
					p.n ..= n
					table.insert(pieces, p)
				end
				put(box("Top", 3.5, 0.16, 1.7, sx * 1.95, 2.8, sz * 1))
				put(box("Leg", 0.16, 2.7, 1.5, sx * 3.5, 1.4, sz * 1, DARK, "Metal"))
				put(box("Monitor", 1.5, 0.9, 0.1, sx * 1.9, 3.6, sz * 0.4, DARK, "SmoothPlastic"))
				put(glow(box("Glow", 1.3, 0.7, 0.04, sx * 1.9, 3.6, sz * 0.47, SCREEN)))
				put(box("Keys", 1.1, 0.06, 0.4, sx * 1.9, 2.92, sz * 1.3, { 60, 64, 72 }))
				put(box("Seat", 1.4, 0.3, 1.2, sx * 1.9, 1.6, sz * 2.7, DARK, "Fabric"))
				put(box("SeatBack", 1.4, 1.4, 0.2, sx * 1.9, 2.5, sz * 3.3, DARK, "Fabric"))
				put(box("Stem", 0.3, 1.4, 0.3, sx * 1.9, 0.75, sz * 2.7, STEEL, "Metal"))
			end
		end
		return pieces
	end)()
)

add(
	"meeting_table",
	"furniture",
	3,
	2,
	4.2,
	980,
	{ 124, 84, 54 },
	"Wood",
	{
		at = { "furniture.tables.work" },
		seg = { "office", "bank" },
		style = { "modern" },
		words = "mesa reuniao sala cadeiras conferencia meeting conference table",
	},
	(function()
		local pieces = {
			box("Top", 9, 0.25, 3.4, 0, 2.95, 0),
			box("LegL", 0.5, 2.8, 2, -3, 1.4, 0, DARK, "Metal"),
			box("LegR", 0.5, 2.8, 2, 3, 1.4, 0, DARK, "Metal"),
			box("Cable", 2.4, 0.05, 0.5, 0, 3.1, 0, DARK, "Metal"),
			box("Laptop", 1.1, 0.08, 0.8, -2.4, 3.12, 0.9, STEEL, "Metal"),
			box("Papers", 0.8, 0.04, 1.1, 1.8, 3.1, -0.8, WHITE),
			cyl("Jug", 0.5, 0.8, 0, 3.5, 0, { 180, 220, 240 }, "Glass"),
		}
		for i = -1, 1 do
			for _, sz in { -1, 1 } do
				local n = `{i + 2}{if sz < 0 then "B" else "F"}`
				local x = i * 3
				table.insert(
					pieces,
					box("Seat" .. n, 1.5, 0.3, 1.3, x, 1.65, sz * 2.7, DARK, "Fabric")
				)
				table.insert(
					pieces,
					box("SeatBack" .. n, 1.5, 1.7, 0.2, x, 2.7, sz * 3.4, DARK, "Fabric")
				)
				table.insert(
					pieces,
					box("SeatStem" .. n, 0.3, 1.4, 0.3, x, 0.8, sz * 2.7, STEEL, "Metal")
				)
			end
		end
		return pieces
	end)()
)

add("executive_desk", "furniture", 2, 2, 5, 1_200, { 84, 50, 34 }, "Wood", {
	at = { "furniture.tables.work" },
	seg = { "office", "bank" },
	style = { "luxury" },
	words = "mesa diretor presidente chefe couro executiva executive boss desk",
}, {
	box("Top", 7.4, 0.3, 3, 0, 3, 0.4),
	box("PedestalL", 1.9, 2.8, 2.6, -2.6, 1.45, 0.4),
	box("PedestalR", 1.9, 2.8, 2.6, 2.6, 1.45, 0.4),
	box("Modesty", 3.4, 2.2, 0.15, 0, 1.75, 1.5),
	box("TrimGold", 7.2, 0.1, 0.06, 0, 2.75, 1.72, GOLD, "Metal"),
	box("Blotter", 2.6, 0.05, 1.5, 0, 3.18, 0, { 30, 64, 52 }, "Fabric"),
	box("Laptop", 1.3, 0.08, 0.9, 0, 3.24, 0, STEEL, "Metal"),
	glow(tilt(box("LaptopView", 1.3, 0.8, 0.06, 0, 3.65, 0.5, SCREEN), 0.2)),
	cyl("LampBase", 0.6, 0.12, -2.7, 3.2, 0.4, GOLD, "Metal"),
	cyl("LampStem", 0.12, 1, -2.7, 3.7, 0.4, GOLD, "Metal"),
	box("LampShade", 1.3, 0.35, 0.6, -2.7, 4.25, 0.4, { 34, 110, 74 }, "SmoothPlastic"),
	box("NamePlate", 1.4, 0.3, 0.2, 2.3, 3.3, 1.2, GOLD, "Metal"),
	box("ChairSeat", 2, 0.5, 1.8, 0, 1.8, -2.4, { 46, 30, 26 }, "Fabric"),
	box("ChairBack", 2, 2.9, 0.4, 0, 3.4, -3.4, { 46, 30, 26 }, "Fabric"),
	box("ChairArmL", 0.3, 0.9, 1.6, -1.1, 2.4, -2.4, { 46, 30, 26 }, "Fabric"),
	box("ChairArmR", 0.3, 0.9, 1.6, 1.1, 2.4, -2.4, { 46, 30, 26 }, "Fabric"),
	box("ChairStem", 0.4, 1.5, 0.4, 0, 0.8, -2.4, STEEL, "Metal"),
})

add(
	"server_rack",
	"furniture",
	1,
	1,
	7,
	850,
	{ 34, 38, 46 },
	"Metal",
	{
		at = { "functional.tech.all" },
		seg = { "office", "bank" },
		style = { "modern" },
		words = "servidor computador rede armario dados server rack network",
	},
	(function()
		local pieces = {
			box("Body", 2.8, 6.8, 2.8, 0, 3.5, 0),
			box("FeetL", 0.4, 0.1, 2.6, -1.1, 0.05, 0, DARK),
			box("FeetR", 0.4, 0.1, 2.6, 1.1, 0.05, 0, DARK),
		}
		for i = 1, 7 do
			local y = 0.9 + (i - 1) * 0.85
			table.insert(
				pieces,
				box(`Unit{i}`, 2.4, 0.65, 0.1, 0, y, 1.44, { 62, 68, 80 }, "Metal")
			)
			table.insert(
				pieces,
				glow(
					box(
						`Led{i}`,
						0.14,
						0.14,
						0.05,
						0.95,
						y,
						1.5,
						if i % 3 == 0 then SCREEN else GREEN
					)
				)
			)
			table.insert(
				pieces,
				glow(
					box(
						`LedB{i}`,
						0.14,
						0.14,
						0.05,
						0.65,
						y,
						1.5,
						if i % 2 == 0 then SCREEN else GREEN
					)
				)
			)
		end
		return pieces
	end)()
)

local SegmentKits = { LIST = LIST }

local byId: { [string]: Kit } = {}
for _, k in LIST do
	byId[k.id] = k
end

function SegmentKits.get(id: string): Kit?
	return byId[id]
end

return SegmentKits
