--!strict
--[[
	VendingKits: modelos das máquinas que vendem sozinhas, por peças simples
	(mesmo formato do SegmentKits). A função está em Config/Machines.

	Nomes de peça que o MachineController usa:
	  Goods_<espaço>_<n>  mercadoria à vista; some conforme o estoque baixa
	  Screen              luz de estado (funcionando, sem estoque, desligada)
	  Outlet              por onde o produto sai
	  Level_<n>           luz acesa a partir do nível n
	`old = true`: o item já existia no Catalog (mesmo id, tamanho e preço) e só
	ganhou o modelo novo. Frente = +Z. Módulo PURO.
]]

local DecorKits = if script ~= nil
	then require(script.Parent.DecorKits)
	else (require :: any)("./DecorKits")

type Piece = DecorKits.Piece
type Rgb = { number }
type Tags = { at: { string }, seg: { string }, words: string?, family: string? }
export type Kit = DecorKits.Kit & { old: boolean?, tags: Tags? }

local DARK: Rgb = { 32, 34, 40 }
local STEEL: Rgb = { 190, 196, 204 }
local WHITE: Rgb = { 242, 243, 245 }
local GLASS: Rgb = { 196, 226, 240 }
local GREEN: Rgb = { 70, 200, 120 }
local GOLD: Rgb = { 255, 196, 61 }

local function box(n: string, s: { number }, p: { number }, c: Rgb?, m: string?, t: number?): Piece
	return { n = n, k = "box", s = s, p = p, c = c, m = m, t = t }
end
-- Cilindro em pé: largura e altura.
local function cyl(n: string, w: number, h: number, p: { number }, c: Rgb?, m: string?): Piece
	return { n = n, k = "cyl", s = { w, h, w }, p = p, c = c, m = m }
end
local function ball(n: string, w: number, p: { number }, c: Rgb?, m: string?, t: number?): Piece
	return { n = n, k = "ball", s = { w, w, w }, p = p, c = c, m = m, t = t }
end
local function glow(p: Piece): Piece
	p.m, p.glow = "Neon", true
	return p
end

-- Luzes de nível (2 a 5) lado a lado.
local function levels(out: { Piece }, x: number, y: number, z: number)
	for n = 2, 5 do
		table.insert(
			out,
			box(
				`Level_{n}`,
				{ 0.14, 0.14, 0.06 },
				{ x + (n - 3.5) * 0.2, y, z },
				DARK,
				"SmoothPlastic"
			)
		)
	end
end

-- Painel de compra: tela, teclado, leitor de cartão e entrada de notas.
local function payPanel(out: { Piece }, x: number, z: number)
	local function add(p: Piece)
		table.insert(out, p)
	end
	add(box("Panel", { 0.86, 3.6, 0.12 }, { x, 3.9, z }, DARK, "SmoothPlastic"))
	add(glow(box("Screen", { 0.66, 0.5, 0.06 }, { x, 5.2, z + 0.08 }, GREEN)))
	add(box("Keypad", { 0.62, 0.7, 0.08 }, { x, 4.38, z + 0.08 }, STEEL, "Metal"))
	add(box("CardReader", { 0.5, 0.3, 0.14 }, { x, 3.66, z + 0.1 }, STEEL, "Metal"))
	levels(out, x, 2.6, z + 0.08)
end

-- Gabinete com vitrine: quatro andares de mercadoria atrás do vidro.
-- form: "can" e "bottle" em pé, "bag" e "bar" em pacote, "toy" em caixa.
local function cabinet(form: string, colors: { Rgb }, trim: Rgb): { Piece }
	local out: { Piece } = {}
	local function add(p: Piece)
		table.insert(out, p)
	end
	-- Frente do gabinete em z = 1.4.
	add(box("Back", { 3.4, 6.4, 0.2 }, { 0, 3.5, -1.4 }, nil, "Metal"))
	add(box("SideL", { 0.16, 6.4, 2.7 }, { -1.62, 3.5, -0.05 }, nil, "Metal"))
	add(box("SideR", { 0.16, 6.4, 2.7 }, { 1.62, 3.5, -0.05 }, nil, "Metal"))
	add(box("Top", { 3.4, 0.2, 2.8 }, { 0, 6.8, -0.05 }, nil, "Metal"))
	add(box("Lining", { 2.2, 4.6, 0.08 }, { -0.44, 4.1, -1.24 }, WHITE, "SmoothPlastic"))
	add(box("Column", { 0.96, 6.1, 2.4 }, { 1.06, 3.5, -0.1 }, nil, "Metal"))
	add(box("Kick", { 3.1, 0.7, 2.6 }, { 0, 0.35, -0.05 }, DARK, "Metal"))
	local sign = glow(box("Sign", { 3.1, 0.5, 0.1 }, { 0, 6.42, 1.36 }, trim))
	sign.light = 8
	add(sign)
	for k = 1, 4 do
		local y = 5.15 - (k - 1) * 1.05
		add(box("Shelf", { 2.1, 0.1, 2.04 }, { -0.44, y - 0.06, -0.18 }, trim, "SmoothPlastic"))
		for n = 1, 4 do
			local x = -0.44 + (n - 2.5) * 0.5
			local c = colors[(k + n * (if form == "toy" then 1 else 0) - 1) % #colors + 1]
			local name = `Goods_{k}_{n}`
			if form == "can" then
				add(cyl(name, 0.38, 0.56, { x, y + 0.24, 0.45 }, c, "Metal"))
			elseif form == "bottle" then
				add(cyl(name, 0.34, 0.76, { x, y + 0.34, 0.45 }, c, "Glass"))
			elseif form == "bag" then
				add(box(name, { 0.42, 0.66, 0.24 }, { x, y + 0.3, 0.45 }, c, "SmoothPlastic"))
			elseif form == "bar" then
				add(box(name, { 0.3, 0.7, 0.3 }, { x, y + 0.32, 0.45 }, c, "SmoothPlastic"))
			else
				add(box(name, { 0.42, 0.44, 0.4 }, { x, y + 0.2, 0.45 }, c, "SmoothPlastic"))
			end
		end
	end
	add(box("Glass", { 2.24, 4.5, 0.06 }, { -0.44, 4, 1.26 }, GLASS, "Glass", 0.72))
	add(box("Outlet", { 1.9, 0.6, 0.12 }, { -0.44, 1.2, 1.26 }, { 14, 14, 17 }, "Metal"))
	add(box("OutletLip", { 2.1, 0.1, 0.24 }, { -0.44, 0.86, 1.28 }, STEEL, "Metal"))
	payPanel(out, 1.06, 1.16)
	return out
end

local function coffee(): { Piece }
	local brown: Rgb = { 92, 58, 36 }
	local out: { Piece } = {
		box("Base", { 3.1, 0.3, 2.6 }, { 0, 0.15, -0.05 }, DARK, "Metal"),
		box("Body", { 3.2, 6.4, 2.3 }, { 0, 3.5, -0.3 }, nil, "Metal"),
		box("Front", { 2, 5.9, 0.16 }, { -0.5, 3.55, 0.9 }, DARK, "SmoothPlastic"),
		glow(box("Sign", { 2.9, 0.5, 0.1 }, { 0, 6.35, 0.98 }, { 255, 214, 150 })),
		box("Nook", { 1.3, 1.5, 0.12 }, { -0.5, 2.5, 0.96 }, { 16, 16, 18 }, "Metal"),
		box("Spout", { 0.5, 0.2, 0.4 }, { -0.5, 3.15, 1.1 }, STEEL, "Metal"),
		box("Outlet", { 1, 0.1, 0.5 }, { -0.5, 1.78, 1.15 }, STEEL, "Metal"),
		cyl("CupStack", 0.34, 0.9, { 0.62, 1.5, 1.05 }, WHITE, "SmoothPlastic"),
		box("Poster", { 1.6, 0.7, 0.05 }, { -0.5, 3.85, 1 }, { 214, 178, 130 }, "SmoothPlastic"),
	}
	-- Dois silos de grãos: o nível de grãos acompanha o estoque.
	for k = 1, 2 do
		local x = -0.5 + (k - 1.5) * 0.9
		for n = 1, 4 do
			table.insert(
				out,
				box(
					`Goods_{k}_{n}`,
					{ 0.66, 0.28, 0.1 },
					{ x, 4.5 + (n - 1) * 0.3, 1 },
					brown,
					"Slate"
				)
			)
		end
		table.insert(out, box("Silo", { 0.76, 1.3, 0.16 }, { x, 4.96, 1.02 }, GLASS, "Glass", 0.7))
	end
	payPanel(out, 1.06, 0.9)
	return out
end

local GUM_COLORS: { Rgb } = {
	{ 240, 60, 60 },
	{ 60, 200, 90 },
	{ 250, 210, 60 },
	{ 70, 120, 230 },
	{ 240, 130, 200 },
	{ 250, 150, 50 },
}

local function gumball(): { Piece }
	local out: { Piece } = {
		cyl("Foot", 1.4, 0.16, { 0, 0.08, 0 }, DARK, "Metal"),
		cyl("Stand", 0.3, 1.3, { 0, 0.8, 0 }, STEEL, "Metal"),
		box("Body", { 1.3, 0.9, 1.3 }, { 0, 1.85, 0 }, nil, "SmoothPlastic"),
		cyl("Collar", 1.5, 0.14, { 0, 2.36, 0 }, STEEL, "Metal"),
		ball("Globe", 1.6, { 0, 3.05, 0 }, GLASS, "Glass", 0.7),
		cyl("Cap", 0.9, 0.2, { 0, 3.84, 0 }, nil, "SmoothPlastic"),
		glow(box("Screen", { 0.5, 0.14, 0.05 }, { 0, 2.16, 0.67 }, GREEN)),
		cyl("Dial", 0.44, 0.12, { 0, 1.9, 0.7 }, STEEL, "Metal"),
		box("Crank", { 0.5, 0.1, 0.08 }, { 0, 1.9, 0.8 }, STEEL, "Metal"),
		box("Outlet", { 0.46, 0.34, 0.16 }, { 0, 1.55, 0.7 }, { 20, 20, 24 }, "Metal"),
	}
	out[8].r = { math.pi / 2, 0, 0 }
	-- Bolas em camadas, de baixo para cima: as de cima somem primeiro.
	for n = 1, 16 do
		local ring = (n - 1) // 6
		local a = n * 2.4
		local r = if ring == 2 then 0.22 else 0.46
		table.insert(
			out,
			ball(
				`Goods_1_{n}`,
				0.3,
				{ math.cos(a) * r, 2.62 + ring * 0.28, math.sin(a) * r },
				GUM_COLORS[(n - 1) % #GUM_COLORS + 1],
				"SmoothPlastic"
			)
		)
	end
	levels(out, 0, 1.3, 0.1)
	return out
end

local function popcorn(): { Piece }
	local cream: Rgb = { 250, 236, 190 }
	local out: { Piece } = {
		box("Cart", { 3, 1.9, 2.2 }, { 0, 1.75, 0 }, nil, "SmoothPlastic"),
		box("Trim", { 3.1, 0.14, 2.3 }, { 0, 2.75, 0 }, GOLD, "Metal"),
		box("PostL", { 0.12, 2, 0.12 }, { -1.4, 3.8, 1 }, GOLD, "Metal"),
		box("PostR", { 0.12, 2, 0.12 }, { 1.4, 3.8, 1 }, GOLD, "Metal"),
		box("PostBL", { 0.12, 2, 0.12 }, { -1.4, 3.8, -1 }, GOLD, "Metal"),
		box("PostBR", { 0.12, 2, 0.12 }, { 1.4, 3.8, -1 }, GOLD, "Metal"),
		box("Case", { 2.8, 1.9, 2 }, { 0, 3.8, 0 }, GLASS, "Glass", 0.75),
		box("Roof", { 3.2, 0.3, 2.5 }, { 0, 4.95, 0 }, nil, "SmoothPlastic"),
		box("RoofTop", { 2.4, 0.3, 1.8 }, { 0, 5.25, 0 }, GOLD, "SmoothPlastic"),
		glow(box("Sign", { 2.4, 0.3, 0.08 }, { 0, 4.95, 1.28 }, { 255, 236, 170 })),
		cyl("Kettle", 0.9, 0.6, { 0, 4.2, -0.3 }, STEEL, "Metal"),
		glow(box("Screen", { 0.6, 0.36, 0.06 }, { 1, 2.3, 1.12 }, GREEN)),
		box("CardReader", { 0.4, 0.26, 0.14 }, { 1, 1.9, 1.14 }, DARK, "Metal"),
		box("Outlet", { 1.2, 0.5, 0.1 }, { -0.4, 2.2, 1.12 }, { 20, 20, 24 }, "Metal"),
		box("OutletLip", { 1.3, 0.08, 0.22 }, { -0.4, 1.92, 1.16 }, GOLD, "Metal"),
		box("Handle", { 2.6, 0.12, 0.12 }, { 0, 2.3, -1.35 }, GOLD, "Metal"),
	}
	for _, x in { -1.1, 0, 1.1 } do
		table.insert(
			out,
			box("Stripe", { 0.36, 0.9, 0.04 }, { x, 1.25, 1.12 }, WHITE, "SmoothPlastic")
		)
	end
	-- Dois montes de pipoca (salgada e doce), em camadas.
	for k = 1, 2 do
		local x = (k - 1.5) * 1.3
		for n = 1, 4 do
			local w = 1.3 - (n - 1) * 0.24
			table.insert(
				out,
				box(
					`Goods_{k}_{n}`,
					{ w, 0.24, 1.6 - (n - 1) * 0.3 },
					{ x, 2.95 + (n - 1) * 0.22, 0.05 },
					if k == 1 then cream else { 226, 168, 84 },
					"Sand"
				)
			)
		end
	end
	for _, x in { -1.3, 1.3 } do
		for _, z in { -0.7, 0.7 } do
			local wheel = cyl("Wheel", 0.84, 0.2, { x, 0.42, z }, DARK, "SmoothPlastic")
			wheel.r = { 0, 0, math.pi / 2 }
			table.insert(out, wheel)
			local hub = cyl("Hub", 0.3, 0.26, { x, 0.42, z }, GOLD, "Metal")
			hub.r = { 0, 0, math.pi / 2 }
			table.insert(out, hub)
		end
	end
	levels(out, 1, 1.55, 1.13)
	return out
end

local LIST: { Kit } = {}
local function add(
	id: string,
	h: number,
	price: number,
	color: Rgb,
	material: string,
	pieces: { Piece },
	tags: Tags?
)
	table.insert(LIST, {
		id = id,
		w = 1,
		d = 1,
		h = h,
		price = price,
		color = color,
		material = material,
		pieces = pieces,
		tags = tags,
		old = if tags then nil else true,
	})
end

local function tags(place: string, family: string, seg: string, words: string): Tags
	local segs = {}
	for s in string.gmatch(seg, "%w+") do
		table.insert(segs, s)
	end
	return {
		at = { `functional.vending.{place}` },
		seg = segs,
		words = words .. " maquina automatica autoatendimento vending machine",
		family = family,
	}
end
local PLACES = "supermarket mall cinema gym hotel"

add(
	"vending_machine",
	7,
	1200,
	{ 200, 40, 50 },
	"Metal",
	cabinet("can", { { 214, 40, 48 }, { 46, 150, 70 }, { 245, 140, 40 }, { 120, 60, 170 } }, WHITE)
)
-- Máquina de pelúcia: a garra desce e sempre entrega a pelúcia comprada.
local function claw(): { Piece }
	local pink: Rgb = { 255, 170, 210 }
	local out: { Piece } = {
		box("Body", { 3.3, 2.4, 3 }, { 0, 1.2, 0 }, nil, "SmoothPlastic"),
		box("Floor", { 3, 0.1, 2.7 }, { 0, 2.45, 0 }, WHITE, "Fabric"),
		box("Back", { 3.2, 3.4, 0.12 }, { 0, 4.1, -1.4 }, pink, "SmoothPlastic"),
		box("Glass", { 3.1, 3.4, 2.7 }, { 0, 4.1, 0 }, GLASS, "Glass", 0.78),
		box("PostL", { 0.16, 3.4, 0.16 }, { -1.56, 4.1, 1.38 }, STEEL, "Metal"),
		box("PostR", { 0.16, 3.4, 0.16 }, { 1.56, 4.1, 1.38 }, STEEL, "Metal"),
		box("Top", { 3.3, 1, 3 }, { 0, 6.3, 0 }, nil, "SmoothPlastic"),
		glow(box("Sign", { 2.8, 0.6, 0.08 }, { 0, 6.3, 1.52 }, { 255, 236, 150 })),
		box("Rail", { 2.8, 0.1, 0.14 }, { 0, 5.72, 0.2 }, STEEL, "Metal"),
		cyl("Cable", 0.07, 0.7, { 0.3, 5.35, 0.2 }, DARK, "Metal"),
		cyl("Hub", 0.4, 0.24, { 0.3, 4.95, 0.2 }, STEEL, "Metal"),
		box("Outlet", { 1, 0.9, 0.1 }, { -0.9, 1, 1.5 }, { 20, 20, 24 }, "Metal"),
		box("Console", { 1.5, 0.3, 0.6 }, { 0.6, 2.3, 1.55 }, DARK, "SmoothPlastic"),
		glow(box("Screen", { 0.5, 0.06, 0.3 }, { 0.95, 2.48, 1.6 }, GREEN)),
		cyl("Stick", 0.1, 0.5, { 0.3, 2.65, 1.6 }, STEEL, "Metal"),
		ball("Knob", 0.24, { 0.3, 2.95, 1.6 }, { 230, 50, 50 }, "SmoothPlastic"),
	}
	for k = -1, 1 do
		local prong = box("Prong", { 0.08, 0.5, 0.1 }, { 0.3 + k * 0.2, 4.68, 0.2 }, STEEL, "Metal")
		prong.r = { 0, 0, k * 0.4 }
		table.insert(out, prong)
	end
	local colors: { Rgb } =
		{ { 250, 200, 80 }, { 120, 200, 250 }, { 250, 150, 190 }, { 150, 230, 140 } }
	for k = 1, 2 do
		for n = 1, 6 do
			table.insert(
				out,
				ball(`Goods_{k}_{n}`, 0.8, {
					-1 + (n - 1) % 3 * 0.55 + (k - 1) * 0.95,
					2.9 + (n - 1) // 3 * 0.45,
					(n % 2 - 0.5) * 1.1,
				}, colors[(k + n) % 4 + 1], "Fabric")
			)
		end
	end
	levels(out, 0.9, 1.6, 1.52)
	return out
end
add("claw_machine", 7, 1100, { 240, 90, 160 }, "SmoothPlastic", claw())
add("gumball_machine", 4, 150, { 200, 40, 40 }, "SmoothPlastic", gumball())
add("popcorn_cart", 6, 700, { 210, 40, 40 }, "SmoothPlastic", popcorn())
add(
	"vending_water",
	7,
	1200,
	{ 40, 120, 200 },
	"Metal",
	cabinet(
		"bottle",
		{ { 150, 205, 240 }, { 110, 180, 230 }, { 190, 225, 245 } },
		{ 190, 230, 255 }
	),
	tags("food", "vending_machine", PLACES, "agua mineral garrafa water bottle")
)
add(
	"vending_juice",
	7,
	1200,
	{ 240, 140, 40 },
	"Metal",
	cabinet(
		"bottle",
		{ { 250, 160, 40 }, { 130, 50, 130 }, { 240, 200, 70 }, { 230, 90, 90 } },
		{ 255, 230, 150 }
	),
	tags("food", "vending_machine", PLACES, "suco nectar cha juice tea")
)
add(
	"vending_energy",
	7,
	1200,
	{ 34, 38, 46 },
	"Metal",
	cabinet(
		"can",
		{ { 70, 220, 90 }, { 40, 120, 230 }, { 235, 235, 240 }, { 230, 60, 60 } },
		{ 120, 255, 140 }
	),
	tags("food", "vending_machine", PLACES, "energetico isotonico energy sports drink")
)
add(
	"vending_snacks",
	7,
	1300,
	{ 240, 180, 40 },
	"Metal",
	cabinet(
		"bag",
		{ { 226, 60, 50 }, { 250, 196, 50 }, { 60, 150, 80 }, { 60, 110, 200 } },
		{ 255, 240, 190 }
	),
	tags("food", "vending_snacks", PLACES, "salgadinho batata amendoim biscoito snack chips")
)
add(
	"vending_chocolate",
	7,
	1300,
	{ 104, 62, 40 },
	"Metal",
	cabinet(
		"bar",
		{ { 92, 52, 34 }, { 190, 40, 50 }, { 236, 222, 196 }, { 70, 60, 150 } },
		{ 255, 214, 160 }
	),
	tags("food", "vending_snacks", PLACES, "chocolate bombom wafer")
)
add(
	"vending_candy",
	7,
	1300,
	{ 236, 110, 170 },
	"Metal",
	cabinet(
		"bag",
		{ { 250, 130, 190 }, { 130, 210, 250 }, { 255, 220, 90 }, { 160, 230, 130 } },
		{ 255, 220, 240 }
	),
	tags("food", "vending_snacks", PLACES, "doce bala pirulito jujuba candy sweets")
)
add(
	"vending_coffee",
	7,
	1500,
	{ 58, 40, 32 },
	"Metal",
	coffee(),
	tags("food", "vending_coffee", "cafe supermarket mall hotel", "cafe cappuccino quente coffee")
)
add(
	"vending_toys",
	7,
	1400,
	{ 110, 80, 200 },
	"Metal",
	cabinet(
		"toy",
		{ { 240, 80, 80 }, { 80, 170, 240 }, { 250, 210, 70 }, { 110, 210, 120 }, { 240, 140, 60 } },
		{ 255, 240, 120 }
	),
	tags("convenience", "vending_toys", "kids mall supermarket", "brinquedo bola carrinho toy")
)

-- Caixa de autoatendimento. Da direita para a esquerda do cliente: apoio da cesta
-- (Belt), leitor (ScanGlass) e sacola (Bag), os nomes que o
-- CheckoutController já anima no caixa comum.
local blue: Rgb = { 70, 160, 230 }
table.insert(LIST, {
	id = "self_checkout",
	w = 1,
	d = 1,
	h = 6,
	price = 1800,
	color = { 236, 239, 244 },
	material = "SmoothPlastic",
	tags = {
		at = { "functional.selfservice.all", "functional.checkout.tills" },
		seg = { "supermarket", "mall" },
		words = "caixa rapido autoatendimento self checkout leitor sem funcionario",
	},
	pieces = {
		box("Plinth", { 3.5, 0.3, 2.2 }, { 0, 0.15, -0.3 }, DARK, "Metal"),
		box("Cabinet", { 1.5, 2.6, 1.9 }, { 0, 1.6, -0.3 }, nil, "SmoothPlastic"),
		box("Accent", { 1.52, 0.2, 1.92 }, { 0, 2.5, -0.3 }, blue, "SmoothPlastic"),
		box("Top", { 1.5, 0.14, 2 }, { 0, 2.97, -0.25 }, STEEL, "Metal"),
		box("ScanGlass", { 0.9, 0.08, 0.9 }, { 0, 3.06, 0 }, { 16, 20, 26 }, "Glass"),
		glow(box("ScanLine", { 0.8, 0.04, 0.06 }, { 0, 3.11, 0 }, { 255, 70, 60 })),
		box("BasketStand", { 0.9, 2.4, 1.3 }, { 1.2, 1.5, -0.2 }, STEEL, "Metal"),
		box("Belt", { 1.1, 0.12, 1.6 }, { 1.2, 2.78, -0.1 }, DARK, "SmoothPlastic"),
		box("Scale", { 1.1, 0.16, 1.6 }, { -1.2, 1.3, -0.1 }, STEEL, "Metal"),
		box("ScaleFoot", { 0.7, 0.9, 1 }, { -1.2, 0.75, -0.2 }, DARK, "Metal"),
		box("BagRack", { 1.1, 0.1, 0.1 }, { -1.2, 3.1, -0.75 }, STEEL, "Metal"),
		box("BagPost", { 0.1, 1.9, 0.1 }, { -1.2, 2.25, -0.85 }, STEEL, "Metal"),
		box("Bag", { 0.8, 1.2, 0.6 }, { -1.2, 1.98, -0.2 }, WHITE, "Fabric"),
		box("Neck", { 0.3, 0.9, 0.3 }, { 0, 3.4, -0.85 }, DARK, "Metal"),
		box("Monitor", { 1.5, 1.2, 0.18 }, { 0, 4.35, -0.75 }, DARK, "SmoothPlastic"),
		glow(box("Display", { 1.34, 1.02, 0.05 }, { 0, 4.35, -0.64 }, blue)),
		box("CardReader", { 0.34, 0.5, 0.2 }, { 0.9, 3.6, -0.7 }, DARK, "SmoothPlastic"),
		box("CardArm", { 0.5, 0.08, 0.08 }, { 0.6, 3.5, -0.8 }, STEEL, "Metal"),
		box("Receipt", { 0.4, 0.06, 0.05 }, { -0.4, 2.1, 0.67 }, { 20, 20, 24 }, "Metal"),
		cyl("Pole", 0.1, 1, { 0.55, 5.4, -0.85 }, STEEL, "Metal"),
		glow(cyl("Beacon", 0.26, 0.24, { 0.55, 5.85, -0.85 }, GREEN)),
	},
})

local VendingKits = { LIST = LIST }

local byId: { [string]: Kit } = {}
for _, kit in LIST do
	byId[kit.id] = kit
end

function VendingKits.get(id: string): Kit?
	return byId[id]
end

return table.freeze(VendingKits)
