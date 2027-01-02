--!strict
--[[
	Packs: embalagem dos produtos que não são lata, garrafa nem caixa comum
	(docs/BRANDS.md): roupa, calçado, ferramenta e autopeça. A mesma receita vale
	na miniatura do fornecedor, no expositor, na cesta e na esteira (GoodsBuild).

	Receita = corpo + peças, em fração da largura, altura e fundura da unidade.
	Origem no centro da base; +Z é a frente. A peça "Front" recebe o nome da marca
	(PackLabel). Cores: "main", "accent" (marca) ou RGB. Módulo PURO.

	RACKS: onde a roupa pendura e empilha em cada expositor de moda, e quais peças
	de enfeite do móvel dão lugar ao estoque de verdade.
]]

type Rgb = { number }
export type Piece = {
	n: string,
	k: string, -- box | cyl (em pé) | rod (deitado em X) | wheel (de frente)
	s: { number },
	p: { number },
	c: Rgb | string,
	m: string?,
}
export type Recipe = { body: Piece, pieces: { Piece } }
export type Surface = {
	y: number,
	clear: number,
	x0: number,
	x1: number,
	z0: number,
	z1: number,
	rows: number?, -- mínimo de filas
}
export type Rack = {
	hide: { string },
	bar: { y: number, x0: number, x1: number, z: number }?,
	surfaces: { Surface },
}

local Packs = {}

local STEEL: Rgb = { 176, 182, 190 }
local DARK: Rgb = { 40, 42, 48 }
local RUBBER: Rgb = { 34, 34, 36 }
local WOOD: Rgb = { 196, 150, 96 }
local RED: Rgb = { 200, 48, 40 }
local WHITE: Rgb = { 244, 242, 236 }

local function piece(n: string, k: string, s: { number }, p: { number }, c: any, m: string?): Piece
	return { n = n, k = k, s = s, p = p, c = c, m = m }
end

-- Família (ou id, sem família) -> forma. Nome exato: "dress" não pega tempero.
Packs.FORM = table.freeze({
	tshirt = "fold",
	jeans = "fold",
	dress = "fold",
	sneakers = "shoebox",
	hammer = "card",
	screwdriver_set = "card",
	nails_screws = "card",
	wall_plugs = "card",
	measuring_tape = "card",
	paint_brush_wall = "card",
	paint_roller = "card",
	sandpaper = "card",
	padlock = "card",
	super_glue = "card",
	part_wiper = "card",
	duct_tape = "roll",
	masking_tape = "roll",
	packing_tape = "roll",
	part_tire = "tire",
	part_oil = "jug",
	part_battery = "battery",
	part_oil_filter = "box",
	part_brake_pads = "box",
} :: { [string]: string })

-- Proporção de cada forma (soma-se a GoodsLayout.SHAPES).
Packs.SHAPES = table.freeze({
	fold = { 1.15, 0.24, 1.3, "box" },
	shoebox = { 1.2, 0.44, 0.8, "box" },
	card = { 0.64, 1, 0.2, "box" },
	roll = { 0.8, 0.8, 0.34, "box" },
	tire = { 1, 1, 0.34, "box" },
	jug = { 0.66, 1, 0.42, "box" },
	battery = { 1, 0.78, 0.6, "box" },
} :: { [string]: { any } })

Packs.CLOTH = table.freeze({
	tshirt = { 96, 150, 176 },
	jeans = { 56, 84, 136 },
	dress = { 186, 72, 104 },
} :: { [string]: Rgb })

-- Ferramenta à mostra na cartela: peças próprias de cada família.
local TOOL: { [string]: { Piece } } = {
	hammer = {
		piece("Handle", "box", { 0.13, 0.5, 0.35 }, { 0, 0.33, 0.1 }, WOOD, "Wood"),
		piece("Head", "box", { 0.62, 0.13, 0.5 }, { 0, 0.62, 0.1 }, STEEL, "Metal"),
	},
	screwdriver_set = {
		piece("HandleA", "cyl", { 0.16, 0.26, 0.5 }, { -0.26, 0.52, 0.1 }, RED),
		piece("HandleB", "cyl", { 0.16, 0.26, 0.5 }, { 0, 0.52, 0.1 }, { 240, 180, 40 }),
		piece("HandleC", "cyl", { 0.16, 0.26, 0.5 }, { 0.26, 0.52, 0.1 }, { 40, 110, 200 }),
		piece("Tips", "box", { 0.58, 0.28, 0.14 }, { 0, 0.25, 0.1 }, STEEL, "Metal"),
	},
	nails_screws = {
		piece("Blister", "box", { 0.72, 0.5, 0.5 }, { 0, 0.36, 0.1 }, STEEL, "Metal"),
	},
	wall_plugs = {
		piece("Blister", "box", { 0.72, 0.5, 0.5 }, { 0, 0.36, 0.1 }, { 226, 110, 50 }),
	},
	measuring_tape = {
		piece("Case", "box", { 0.66, 0.4, 0.8 }, { 0, 0.4, 0.05 }, { 206, 62, 44 }),
		piece("Blade", "box", { 0.16, 0.12, 0.3 }, { 0.3, 0.16, 0.1 }, WHITE),
	},
	paint_brush_wall = {
		piece("Handle", "box", { 0.18, 0.28, 0.35 }, { 0, 0.55, 0.1 }, WOOD, "Wood"),
		piece("Ferrule", "box", { 0.56, 0.1, 0.5 }, { 0, 0.38, 0.1 }, STEEL, "Metal"),
		piece("Bristle", "box", { 0.54, 0.24, 0.45 }, { 0, 0.21, 0.1 }, { 70, 54, 42 }, "Fabric"),
	},
	paint_roller = {
		piece("Roll", "rod", { 0.76, 0.16, 0.8 }, { 0, 0.56, 0.05 }, WHITE, "Fabric"),
		piece("Handle", "box", { 0.15, 0.4, 0.4 }, { 0, 0.28, 0.1 }, RED),
	},
	sandpaper = {
		piece("Sheet", "box", { 0.76, 0.56, 0.2 }, { 0, 0.38, -0.1 }, { 150, 96, 60 }, "Sand"),
	},
	padlock = {
		piece("Lock", "box", { 0.5, 0.28, 0.7 }, { 0, 0.28, 0.1 }, { 214, 172, 70 }, "Metal"),
		piece("Shackle", "wheel", { 0.4, 0.26, 0.3 }, { 0, 0.44, 0.05 }, STEEL, "Metal"),
	},
	super_glue = {
		piece("Tube", "cyl", { 0.24, 0.34, 0.7 }, { 0, 0.3, 0.1 }, WHITE),
		piece("Tip", "cyl", { 0.1, 0.12, 0.3 }, { 0, 0.53, 0.1 }, RED),
	},
	part_wiper = {
		piece("Blade", "box", { 0.14, 0.64, 0.4 }, { -0.16, 0.38, 0.1 }, RUBBER),
		piece("Arm", "box", { 0.1, 0.4, 0.4 }, { 0.16, 0.38, 0.1 }, STEEL, "Metal"),
	},
}

local TAPE: { [string]: Rgb } = {
	duct_tape = { 150, 154, 160 },
	masking_tape = { 236, 218, 168 },
	packing_tape = { 190, 146, 92 },
}

-- Enfeite da peça dobrada: gola, cós ou laço.
local FOLD_TOP: { [string]: Piece } = {
	tshirt = piece(
		"Collar",
		"box",
		{ 0.4, 0.14, 0.1 },
		{ 0, 1, -0.36 },
		{ 72, 118, 142 },
		"Fabric"
	),
	jeans = piece("Waist", "box", { 0.98, 0.16, 0.14 }, { 0, 1, -0.4 }, { 40, 60, 100 }, "Fabric"),
	dress = piece("Bow", "box", { 0.3, 0.2, 0.12 }, { 0, 1.02, -0.3 }, { 130, 40, 70 }, "Fabric"),
}

-- Receita de um produto embalado; nil = forma comum do GoodsBuild.
function Packs.recipe(product: any): Recipe?
	local key = product.family or product.id
	local form = Packs.FORM[key]
	if form == "fold" then
		return {
			body = piece("Unit", "box", { 1, 1, 1 }, { 0, 0.5, 0 }, Packs.CLOTH[key], "Fabric"),
			pieces = {
				-- Cinta de papel em volta da peça dobrada.
				piece("Front", "box", { 0.62, 1.06, 1.03 }, { 0, 0.5, 0 }, "accent"),
				FOLD_TOP[key],
			},
		}
	elseif form == "shoebox" then
		return {
			body = piece("Unit", "box", { 0.97, 0.76, 0.95 }, { 0, 0.38, 0 }, "main"),
			pieces = {
				piece("Lid", "box", { 1, 0.28, 1 }, { 0, 0.86, 0 }, "accent"),
				piece("Front", "box", { 0.78, 0.56, 0.03 }, { 0, 0.38, 0.485 }, "accent"),
			},
		}
	elseif form == "card" then
		local pieces = {
			piece("Front", "box", { 0.94, 0.22, 0.14 }, { 0, 0.86, -0.28 }, "accent"),
		}
		for _, p in TOOL[key] do
			table.insert(pieces, p)
		end
		return {
			body = piece("Unit", "box", { 1, 1, 0.1 }, { 0, 0.5, -0.4 }, "main"),
			pieces = pieces,
		}
	elseif form == "roll" then
		return {
			body = piece("Unit", "wheel", { 1, 1, 0.9 }, { 0, 0.5, -0.05 }, TAPE[key]),
			pieces = {
				piece("Core", "wheel", { 0.5, 0.5, 0.94 }, { 0, 0.5, -0.03 }, "main"),
				piece("Front", "box", { 0.9, 0.3, 0.04 }, { 0, 0.5, 0.47 }, "accent"),
			},
		}
	elseif form == "tire" then
		return {
			body = piece("Unit", "wheel", { 1, 1, 0.9 }, { 0, 0.5, -0.05 }, RUBBER),
			pieces = {
				piece("Hole", "wheel", { 0.56, 0.56, 0.93 }, { 0, 0.5, -0.03 }, { 92, 94, 100 }),
				piece("Front", "box", { 0.72, 0.22, 0.05 }, { 0, 0.5, 0.465 }, "accent"),
			},
		}
	elseif form == "jug" then
		return {
			body = piece("Unit", "box", { 1, 0.78, 1 }, { 0, 0.39, 0 }, "main"),
			pieces = {
				piece("Neck", "box", { 0.44, 0.1, 0.6 }, { -0.24, 0.82, 0 }, "main"),
				piece("Cap", "cyl", { 0.36, 0.12, 0.56 }, { -0.24, 0.93, 0 }, DARK),
				piece("Handle", "box", { 0.44, 0.09, 0.3 }, { 0.26, 0.92, 0 }, "main"),
				piece("Post", "box", { 0.1, 0.1, 0.3 }, { 0.43, 0.825, 0 }, "main"),
				piece("Front", "box", { 0.84, 0.42, 0.04 }, { 0, 0.38, 0.5 }, "accent"),
			},
		}
	elseif form == "battery" then
		return {
			body = piece("Unit", "box", { 1, 0.74, 1 }, { 0, 0.37, 0 }, DARK),
			pieces = {
				piece("Top", "box", { 1.01, 0.14, 1.01 }, { 0, 0.79, 0 }, "main"),
				piece("PoleA", "cyl", { 0.14, 0.14, 0.24 }, { -0.34, 0.93, 0 }, RED),
				piece("PoleB", "cyl", { 0.14, 0.14, 0.24 }, { 0.34, 0.93, 0 }, STEEL, "Metal"),
				piece("Front", "box", { 0.86, 0.44, 0.03 }, { 0, 0.37, 0.5 }, "accent"),
			},
		}
	end
	return nil
end

-- Roupa no cabide: comprimento e peças. A largura vem do espaço na barra.
Packs.HANG = table.freeze({
	tshirt = { h = 1.7, d = 1.25, sleeve = 0.34 },
	jeans = { h = 2.3, d = 0.9 },
	dress = { h = 2.7, d = 1.2, sleeve = 0.12 },
} :: { [string]: { h: number, d: number, sleeve: number? } })

function Packs.hung(product: any): Recipe?
	local key = product.family or product.id
	local hang = Packs.HANG[key]
	if not hang then
		return nil
	end
	local cloth = Packs.CLOTH[key]
	local pieces = {
		piece(
			"Hook",
			"box",
			{ 0.3, 0.2 / hang.h, 0.05 },
			{ 0, 1 + 0.1 / hang.h, 0 },
			STEEL,
			"Metal"
		),
		-- Etiqueta pendurada, na cor da marca.
		piece("Tag", "box", { 0.5, 0.3 / hang.h, 0.16 }, { 0, 0.5, 0.56 }, "main"),
	}
	if hang.sleeve then
		table.insert(
			pieces,
			piece(
				"Sleeves",
				"box",
				{ 0.9, hang.sleeve, 1.3 },
				{ 0, 0.98 - hang.sleeve / 2, 0 },
				cloth,
				"Fabric"
			)
		)
	end
	return {
		body = piece("Unit", "box", { 1, 1, 1 }, { 0, 0.5, 0 }, cloth, "Fabric"),
		pieces = pieces,
	}
end

local function surface(
	y: number,
	clear: number,
	x: number,
	z0: number,
	z1: number,
	rows: number?
): Surface
	return { y = y, clear = clear, x0 = -x, x1 = x, z0 = z0, z1 = z1, rows = rows }
end

Packs.RACKS = table.freeze({
	clothes_rack = {
		hide = { "^Cloth%d" },
		bar = { y = 4.5, x0 = -3.3, x1 = 3.3, z = 0 },
		surfaces = { surface(0.2, 3.6, 3.3, -1, 1, 2) },
	},
	clothes_wall = {
		hide = { "^Cloth%d", "^Folded%d" },
		bar = { y = 4.42, x0 = -3.4, x1 = 3.4, z = -0.5 },
		surfaces = { surface(0.4, 3.6, 3.6, -1.5, 1.1, 2) },
	},
	clothes_table = {
		hide = { "^Shirt%d", "^Pants%d" },
		surfaces = { surface(1.2, 1.4, 3.2, -1.3, 1.3, 2), surface(2.925, 1.6, 3.6, -1.5, 1.5, 2) },
	},
	shoe_shelf = {
		hide = { "^Shoe%d" },
		surfaces = {
			surface(1.075, 1.2, 3.6, -1.1, 1.2),
			surface(2.475, 1.2, 3.6, -1.1, 1.2),
			surface(3.875, 1.2, 3.6, -1.1, 1.2),
		},
	},
	shoe_wall = {
		hide = { "^Shoe[LR]%d" },
		surfaces = {
			surface(1.37, 1, 3.5, -1.5, 0.35),
			surface(2.62, 1, 3.5, -1.5, 0.35),
			surface(3.87, 1, 3.5, -1.5, 0.35),
		},
	},
} :: { [string]: Rack })

-- Peça de enfeite do móvel que o estoque desenhado substitui?
function Packs.isSample(itemId: string, name: string): boolean
	local rack = Packs.RACKS[itemId]
	for _, pattern in if rack then rack.hide else {} do
		if string.find(name, pattern) then
			return true
		end
	end
	return false
end

return table.freeze(Packs)
