--!strict
--[[
	GoodsLayout: mercadoria física nos expositores (diretriz de realismo, R1).

	O servidor só diz quanto há (atributos Units/Units2 do expositor). Este
	módulo PURO decide, no cliente:
	- a forma de cada produto (lata, garrafa, caixa de leite, saco, pacote,
	  pote, pão, fruta...) a partir da família, do id e da categoria;
	- a grade de posições de um expositor (uma posição por unidade, até a
	  capacidade) a partir das prateleiras do móvel;
	- quantas posições ficam visíveis para uma quantidade (50 -> 50, 49 -> 49).
	O expositor continua sendo uma peça de construção só.
]]

local Packs = if script ~= nil
	then require(script.Parent.Parent.Config.Packs)
	else (require :: any)("../Config/Packs")

local GoodsLayout = {}

export type Form =
	"can"
	| "bottle"
	| "carton"
	| "tub"
	| "pack"
	| "bag"
	| "box"
	| "jar"
	| "loaf"
	| "fruit"
	| "ball"
	| "fold"
	| "shoebox"
	| "card"
	| "roll"
	| "tire"
	| "jug"
	| "battery"
export type Level = { y: number, clear: number, x0: number, x1: number, z0: number, z1: number }
export type Slot = {
	x: number,
	y: number,
	z: number,
	w: number,
	h: number,
	d: number,
	section: number,
	hang: boolean?, -- pendurada na barra: y é a barra
}

-- Proporções (largura, altura, profundidade) e se é redonda (cilindro/bola).
local SHAPES: { [string]: { any } } = {
	can = { 0.62, 1, 0.62, "cyl" },
	bottle = { 0.42, 1, 0.42, "cyl" },
	carton = { 0.5, 1, 0.5, "box" },
	tub = { 0.8, 0.6, 0.8, "cyl" },
	pack = { 0.9, 0.7, 0.32, "box" },
	bag = { 0.8, 1, 0.45, "box" },
	box = { 0.75, 1, 0.32, "box" },
	jar = { 0.6, 0.8, 0.6, "cyl" },
	loaf = { 0.95, 0.5, 0.5, "box" },
	fruit = { 0.7, 0.7, 0.7, "ball" },
	ball = { 0.9, 0.9, 0.9, "ball" },
}
for form, shape in Packs.SHAPES do
	SHAPES[form] = shape
end
GoodsLayout.SHAPES = table.freeze(SHAPES)

-- Palavras do id/família -> forma. A primeira regra que casar vale.
local RULES: { { string | Form } } = {
	{ "^acai_cream_", "tub" }, -- creme com sabor: pote, não fruta
	{ "^acai_party", "tub" }, -- balde de 10 litros
	{ "^bake_", "loaf" }, -- padaria própria: pão, doce e bolo na vitrine
	{ "cookie", "pack" },
	{ "cracker", "pack" },
	{ "chips", "pack" },
	{ "candy", "pack" },
	{ "canned", "can" },
	{ "_can$", "can" },
	{ "tuna", "can" },
	{ "sardine", "can" },
	{ "mackerel", "can" },
	{ "corned", "can" },
	{ "condensed", "can" },
	{ "wet_", "can" },
	{ "soda", "can" },
	{ "^cola", "can" },
	{ "_cola", "can" },
	{ "guarana", "can" },
	{ "energy", "can" },
	{ "tonic", "can" },
	{ "ginger_ale", "can" },
	{ "tubaina", "can" },
	{ "jar", "jar" },
	{ "jam", "jar" },
	{ "honey", "jar" },
	{ "mayo", "jar" },
	{ "pickle", "jar" },
	{ "olives", "jar" },
	{ "peanut_butter", "jar" },
	{ "spread", "jar" },
	{ "pesto", "jar" },
	{ "capers", "jar" },
	{ "palm_heart", "jar" },
	{ "dulce", "jar" },
	{ "baby_food", "jar" },
	{ "yogurt", "tub" },
	{ "cream_cheese", "tub" },
	{ "requeijao", "tub" },
	{ "butter", "tub" },
	{ "margarine", "tub" },
	{ "pudding", "tub" },
	{ "ice_cream", "tub" },
	{ "gelato", "tub" },
	{ "sorbet", "tub" },
	{ "_tub", "tub" },
	{ "_cup", "tub" },
	{ "hummus", "tub" },
	{ "milk", "carton" },
	{ "kefir", "carton" },
	{ "buttermilk", "carton" },
	{ "heavy_cream", "carton" },
	{ "fresh_cream", "carton" },
	{ "whipped", "carton" },
	{ "juice", "carton" },
	{ "nectar", "carton" },
	{ "_drink", "carton" },
	{ "_box", "box" },
	{ "oil", "bottle" },
	{ "vinegar", "bottle" },
	{ "sauce", "bottle" },
	{ "ketchup", "bottle" },
	{ "mustard$", "bottle" },
	{ "syrup", "bottle" },
	{ "water", "bottle" },
	{ "shampoo", "bottle" },
	{ "conditioner", "bottle" },
	{ "detergent", "bottle" },
	{ "bleach", "bottle" },
	{ "softener", "bottle" },
	{ "cleaner", "bottle" },
	{ "lotion", "bottle" },
	{ "wash", "bottle" },
	{ "spray", "bottle" },
	{ "mouthwash", "bottle" },
	{ "drops", "bottle" },
	{ "sunscreen", "bottle" },
	{ "lemonade", "bottle" },
	{ "tea$", "bottle" },
	{ "kombucha", "bottle" },
	{ "shake", "bottle" },
	{ "rice", "bag" },
	{ "beans", "bag" },
	{ "lentils", "bag" },
	{ "flour", "bag" },
	{ "sugar", "bag" },
	{ "salt", "bag" },
	{ "oats", "bag" },
	{ "oatmeal", "bag" },
	{ "quinoa", "bag" },
	{ "couscous", "bag" },
	{ "cornmeal", "bag" },
	{ "farofa", "bag" },
	{ "_food", "bag" },
	{ "litter", "bag" },
	{ "diapers", "bag" },
	{ "seed", "bag" },
	{ "soil", "bag" },
	{ "bread", "loaf" },
	{ "loaf", "loaf" },
	{ "toast", "loaf" },
	{ "buns", "loaf" },
	{ "bagel", "loaf" },
	{ "brioche", "loaf" },
	{ "croissant", "loaf" },
	{ "panettone", "loaf" },
	{ "cake", "loaf" },
	{ "sourdough", "loaf" },
	{ "cereal", "box" },
	{ "flakes", "box" },
	{ "mix", "box" },
	{ "capsules", "box" },
	{ "tea_bags", "box" },
	{ "gelatin", "box" },
	{ "toothpaste", "box" },
	{ "tomato$", "fruit" },
	{ "potato$", "fruit" },
	{ "onion$", "fruit" },
	{ "orange$", "fruit" },
	{ "apple$", "fruit" },
	{ "banana$", "fruit" },
	{ "lemon$", "fruit" },
	{ "ball$", "ball" },
}

-- Forma quando nenhuma palavra casou.
local BY_CATEGORY: { [string]: Form } = {
	drinks = "bottle",
	dairy = "tub",
	frozen = "box",
	grocery = "pack",
	household = "pack",
	personal = "bottle",
	pet = "pack",
	pharmacy = "box",
	produce = "fruit",
	stationery = "box",
	toys = "box",
}

function GoodsLayout.formOf(product: any): Form
	local name = (product and (product.family or product.id)) or ""
	if Packs.FORM[name] then
		return Packs.FORM[name] :: any
	end
	for _, rule in RULES do
		if string.find(name, rule[1] :: string) then
			return rule[2] :: Form
		end
	end
	if product and product.id ~= name then
		for _, rule in RULES do
			if string.find(product.id, rule[1] :: string) then
				return rule[2] :: Form
			end
		end
	end
	return BY_CATEGORY[product and product.category or ""] or "box"
end

-- Cor estável a partir de um texto (marca fictícia, família).
local PALETTE = {
	{ 214, 48, 49 },
	{ 232, 126, 36 },
	{ 241, 196, 15 },
	{ 46, 160, 90 },
	{ 26, 128, 188 },
	{ 120, 70, 170 },
	{ 230, 90, 150 },
	{ 240, 240, 235 },
	{ 40, 44, 52 },
	{ 150, 95, 55 },
	{ 20, 150, 150 },
	{ 190, 30, 70 },
}
function GoodsLayout.colorOf(key: string): { number }
	local h = 0
	for i = 1, #key do
		h = (h * 31 + string.byte(key, i)) % 1000003
	end
	return PALETTE[h % #PALETTE + 1]
end

-- Cor de fruta e verdura pela família.
GoodsLayout.FRUIT = table.freeze({
	tomato = { 210, 40, 35 },
	potato = { 175, 135, 85 },
	onion = { 225, 200, 160 },
	orange = { 245, 140, 30 },
	apple = { 200, 30, 40 },
	banana = { 245, 215, 60 },
	lemon = { 150, 200, 50 },
	-- Produtos sem família são achados pelo próprio id.
	bananas = { 245, 215, 60 },
	apples = { 200, 30, 40 },
	tomatoes = { 210, 40, 35 },
	acai_banana = { 245, 215, 60 },
	snack_tomato = { 210, 40, 35 },
	snack_potato = { 175, 135, 85 },
	eggs = { 232, 200, 168 },
	sun_dried_tomato = { 165, 42, 30 },
	dried_banana = { 190, 140, 60 },
	frozen_pineapple = { 240, 205, 80 },
} :: { [string]: { number } })

-- Grade de posições: `capacity` posições espalhadas pelos níveis, em
-- `sections` partes lado a lado (gôndola de 2 produtos). Ordem: a fila da
-- frente de todos os níveis, depois as de trás; em cada fila, de baixo para
-- cima e da esquerda para a direita. A última posição é a primeira a sumir:
-- com pouco estoque, toda prateleira ainda mostra mercadoria na frente (antes
-- a banca e a ilha enchiam só um lado).
function GoodsLayout.slots(levels: { Level }, capacity: number, sections: number): { Slot }
	local out: { Slot } = {}
	if #levels == 0 or capacity <= 0 then
		return out
	end
	sections = math.max(1, sections)
	local perSection = math.ceil(capacity / sections)
	for s = 1, sections do
		local perLevel = math.ceil(perSection / #levels)
		local placed = 0
		local byRow: { { Slot } } = { {}, {}, {} }
		for _, lv in levels do
			local width = (lv.x1 - lv.x0) / sections
			local x0 = lv.x0 + width * (s - 1)
			local depth = lv.z1 - lv.z0
			local rows = if depth >= 3.2 then 3 elseif depth >= 1.6 then 2 else 1
			local cols = math.max(1, math.ceil(perLevel / rows))
			local sw, sd = width / cols, depth / rows
			local n = 0
			for row = 1, rows do
				for col = 1, cols do
					if n >= perLevel or placed >= perSection then
						break
					end
					n += 1
					placed += 1
					table.insert(byRow[row], {
						x = x0 + (col - 0.5) * sw,
						y = lv.y,
						-- Frente (z maior) primeiro.
						z = lv.z1 - (row - 0.5) * sd,
						w = sw,
						h = lv.clear,
						d = sd,
						section = s,
					})
				end
			end
		end
		for _, line in byRow do
			table.move(line, 1, #line, #out + 1, out)
		end
	end
	return out
end

-- Quantas posições aparecem para `units` numa seção de `capacity`
-- posições (mostra 1 enquanto houver ao menos 1; vazio = 0).
function GoodsLayout.visible(units: number, capacity: number, slotCount: number): number
	if units <= 0 or slotCount <= 0 then
		return 0
	end
	if capacity <= slotCount then
		return math.min(units, slotCount)
	end
	return math.clamp(math.ceil(units * slotCount / capacity), 1, slotCount)
end

-- Tamanho da peça dentro da posição, mantendo a proporção da forma.
function GoodsLayout.fit(form: Form, slot: Slot): (number, number, number)
	local p = GoodsLayout.SHAPES[form] or GoodsLayout.SHAPES.box
	local k = math.min(slot.w / p[1], slot.h / p[2], slot.d / p[3]) * 0.82
	return p[1] * k, p[2] * k, p[3] * k
end

-- Posições de um expositor de moda (Packs.RACKS): roupa na barra, se houver;
-- o resto em pilhas sobre as prateleiras. Ordem: primeiro a camada de baixo de
-- todas as pilhas; a de cima é a primeira a sumir.
function GoodsLayout.rack(itemId: string, product: any, capacity: number): { Slot }
	local out: { Slot } = {}
	local rack = Packs.RACKS[itemId]
	if not rack or capacity <= 0 then
		return out
	end
	local hang = Packs.HANG[product.family or product.id]
	local bar = rack.bar
	if hang and bar then
		local step = (bar.x1 - bar.x0) / capacity
		-- Espalha pela barra inteira mesmo com pouco estoque (passo primo com a
		-- capacidade visita cada posição uma vez).
		local jump = 1
		for try = math.floor(capacity * 0.38), capacity do
			local a, b = math.max(1, try), capacity
			while b ~= 0 do
				a, b = b, a % b
			end
			if a == 1 then
				jump = math.max(1, try)
				break
			end
		end
		for i = 0, capacity - 1 do
			table.insert(out, {
				x = bar.x0 + ((i * jump) % capacity + 0.5) * step,
				y = bar.y,
				z = bar.z,
				w = math.min(0.16, step * 0.65),
				h = hang.h,
				d = hang.d,
				section = 1,
				hang = true,
			})
		end
		return out
	end
	local shape = SHAPES[GoodsLayout.formOf(product)]
	local uw, uh, ud = shape[1], shape[2], shape[3]
	local rows, total = 0, 0
	repeat
		rows += 1
		total = 0
		for _, s in rack.surfaces do
			local cols = math.floor((s.x1 - s.x0) / (uw + 0.08))
			total += cols * math.max(rows, s.rows or 1) * math.floor(s.clear / uh)
		end
	until total >= capacity or rows >= 3
	for layer = 0, 20 do
		for _, s in rack.surfaces do
			local cols = math.floor((s.x1 - s.x0) / (uw + 0.08))
			local n = math.max(rows, s.rows or 1)
			local sw, sd = (s.x1 - s.x0) / cols, (s.z1 - s.z0) / n
			if (layer + 1) * uh > s.clear then
				continue
			end
			for row = 1, n do
				for col = 1, cols do
					if #out < capacity then
						-- fit() deixa folga de 0,82: a posição já vem com ela, e a
						-- pilha encosta uma unidade na outra.
						table.insert(out, {
							x = s.x0 + (col - 0.5) * sw,
							y = s.y + layer * uh,
							z = s.z1 - (row - 0.5) * sd,
							w = uw / 0.82,
							h = uh / 0.82,
							d = ud / 0.82,
							section = 1,
						})
					end
				end
			end
		end
	end
	return out
end

return GoodsLayout
