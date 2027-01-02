--!strict
--[[
	Brands: registro central de marcas (diretriz de 2027-01-02, docs/BRANDS.md).

	Marca real (empresa do Breno) só aparece onde está liberada em `envs`. Fora
	dali o jogo mostra a marca fictícia de `standIn`, com as mesmas peças. TESTE e
	produção ficam fora da lista até cumprir as regras de publicidade do Roblox.
	`status = "pending"`: reservada; falta a confirmação dos direitos.

	Logo: `logo` é o id da imagem enviada ao Roblox. 0 = ainda não enviada, e o
	jogo escreve o nome no lugar. Trocar o id aqui troca a marca em tudo.

	Marcas fictícias: cor da embalagem por nome (o campo `brand` de ProductLots).
	Módulo PURO.
]]

type Rgb = { number }

export type Brand = {
	id: string,
	name: string,
	real: boolean?,
	status: string?, -- "approved" | "pending" (marcas reais)
	envs: { [string]: boolean }?,
	standIn: string?,
	logo: number,
	logoRatio: number, -- largura / altura da imagem
	-- Nome em duas linhas com cor própria, enquanto a imagem não existe.
	lines: { { text: string, color: Rgb } },
	main: Rgb,
	accent: Rgb,
	paper: Rgb, -- fundo do logotipo e dos copos
}

local Brands = {}

local PURPLE: Rgb = { 164, 60, 136 }

Brands.LIST = table.freeze({
	bigacai = {
		id = "bigacai",
		name = "Big Açaí",
		real = true,
		status = "approved",
		-- Só no Studio. Para liberar a TESTE (nome e logo juntos), com a
		-- autorização do Breno: acrescentar `test = true`.
		envs = { dev = true },
		standIn = "casaroxa",
		logo = 0, -- enviar branding/bigacai/logo-original.png e pôr o id aqui
		logoRatio = 1,
		lines = {
			{ text = "BIG", color = { 230, 56, 59 } },
			{ text = "AÇAÍ", color = PURPLE },
		},
		main = PURPLE,
		accent = { 255, 236, 0 },
		paper = { 255, 255, 255 },
	},
	casaroxa = {
		id = "casaroxa",
		name = "Casa Roxa",
		logo = 0,
		logoRatio = 1,
		lines = {
			{ text = "CASA", color = { 70, 120, 70 } },
			{ text = "ROXA", color = { 96, 50, 130 } },
		},
		main = { 96, 50, 130 },
		accent = { 150, 205, 110 },
		paper = { 250, 246, 238 },
	},
	vetorial = {
		id = "vetorial",
		name = "Vetorial Marketing",
		real = true,
		status = "pending",
		logo = 0,
		logoRatio = 1,
		lines = {},
		main = { 90, 90, 96 },
		accent = { 200, 200, 204 },
		paper = { 255, 255, 255 },
	},
	vecredito = {
		id = "vecredito",
		name = "VE Crédito",
		real = true,
		status = "pending",
		logo = 0,
		logoRatio = 1,
		lines = {},
		main = { 90, 90, 96 },
		accent = { 200, 200, 204 },
		paper = { 255, 255, 255 },
	},
	itroca = {
		id = "itroca",
		name = "iTroca Prime",
		real = true,
		status = "pending",
		logo = 0,
		logoRatio = 1,
		lines = {},
		main = { 90, 90, 96 },
		accent = { 200, 200, 204 },
		paper = { 255, 255, 255 },
	},
} :: { [string]: Brand })

-- Pode mostrar a marca aqui? PlaceId desconhecido resolve "dev" e pode ser a
-- produção sem id preenchido: fora do Studio só vale a experiência de TESTE.
function Brands.allowed(id: string, env: string, isStudio: boolean): boolean
	local b = Brands.LIST[id]
	if not b then
		return false
	elseif not b.real then
		return true
	elseif b.status ~= "approved" or not b.envs or not b.envs[env] then
		return false
	end
	return isStudio or env == "test"
end

-- Marca que este aparelho mostra para o id pedido (nil = nenhuma).
function Brands.look(id: string, env: string, isStudio: boolean): Brand?
	local b = Brands.LIST[id]
	if not b then
		return nil
	elseif Brands.allowed(id, env, isStudio) then
		return b
	end
	return if b.standIn then Brands.LIST[b.standIn] else nil
end

-- Ids das marcas reais liberadas aqui (ligam os textos "chave@marca").
function Brands.enabled(env: string, isStudio: boolean): { string }
	local out = {}
	for id, b in Brands.LIST do
		if b.real and Brands.allowed(id, env, isStudio) then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- Marcas fictícias das mercadorias: cor da embalagem e da faixa. A faixa muda
-- com o tipo do produto, mas a cor principal é sempre a da marca.
Brands.PACKAGING = table.freeze({
	["Aurel"] = { font = "Garamond", main = { 205, 164, 74 }, accent = { 40, 36, 44 } },
	["Bravana"] = { font = "Bangers", main = { 196, 52, 44 }, accent = { 250, 222, 120 } },
	["Brincalar"] = { font = "LuckiestGuy", main = { 250, 150, 40 }, accent = { 50, 120, 210 } },
	["Brisamar"] = { font = "Oswald", main = { 40, 150, 190 }, accent = { 240, 246, 250 } },
	["Brisol"] = { font = "FredokaOne", main = { 252, 200, 50 }, accent = { 220, 70, 50 } },
	["Dona Célia"] = { font = "Kalam", main = { 150, 40, 60 }, accent = { 250, 238, 214 } },
	["Escriba"] = { font = "SpecialElite", main = { 44, 62, 110 }, accent = { 240, 200, 80 } },
	["FarmaVida"] = { font = "Nunito", main = { 238, 244, 242 }, accent = { 30, 150, 110 } },
	["Fornalha"] = { font = "Merriweather", main = { 176, 104, 50 }, accent = { 252, 226, 170 } },
	["Limpáx"] = { font = "TitilliumWeb", main = { 40, 110, 210 }, accent = { 250, 250, 250 } },
	["Ludo & Cia"] = { font = "Cartoon", main = { 120, 80, 190 }, accent = { 250, 210, 70 } },
	["Lumarê"] = { font = "Bodoni", main = { 236, 160, 180 }, accent = { 250, 246, 240 } },
	["Fio Sereno"] = { font = "GrenzeGotisch", main = { 62, 78, 92 }, accent = { 244, 236, 222 } },
	["Motorva"] = { font = "Arcade", main = { 214, 60, 36 }, accent = { 248, 246, 240 } },
	["Nortense"] = { font = "Fondamento", main = { 30, 100, 80 }, accent = { 240, 214, 140 } },
	["Oca Viva"] = { font = "AmaticSC", main = { 120, 160, 60 }, accent = { 250, 244, 220 } },
	["Petuxa"] = { font = "PatrickHand", main = { 240, 120, 70 }, accent = { 60, 60, 70 } },
	["Pisaleve"] = { font = "Sarpanch", main = { 30, 128, 140 }, accent = { 252, 232, 120 } },
	["Pratávio"] = { font = "Michroma", main = { 84, 92, 104 }, accent = { 240, 190, 70 } },
	["Quintalzinho"] = { font = "IndieFlower", main = { 70, 150, 70 }, accent = { 252, 236, 160 } },
	["Traço"] = { font = "Jura", main = { 36, 40, 48 }, accent = { 90, 200, 220 } },
	["Vitális"] = { font = "JosefinSans", main = { 150, 210, 200 }, accent = { 250, 250, 250 } },
} :: { [string]: { main: Rgb, accent: Rgb, font: string } })

-- Produtos sem marca no nome (id ou família): só a embalagem leva uma.
Brands.BASIC = table.freeze({
	soda_can = "Bravana",
	water_bottle = "Brisamar",
	juice_box = "Quintalzinho",
	rice_bag = "Nortense",
	pasta = "Dona Célia",
	cookies = "Petuxa",
	ice_cream = "Brisamar",
	frozen_pizza = "Bravana",
	frozen_fries = "Pratávio",
	-- Moda: a família vale para todos os tamanhos.
	tshirt = "Fio Sereno",
	jeans = "Fio Sereno",
	dress = "Fio Sereno",
	sneakers = "Pisaleve",
	part_oil = "Motorva",
	part_oil_filter = "Motorva",
	part_brake_pads = "Motorva",
	part_tire = "Motorva",
	part_battery = "Motorva",
	part_wiper = "Motorva",
} :: { [string]: string })

function Brands.nameOf(product: any): string?
	return product.brand or Brands.BASIC[product.id or ""] or Brands.BASIC[product.family or ""]
end

-- Contraste entre duas cores (WCAG): 1 a 21.
local function light(c: Rgb): number
	local sum = 0
	for i, k in { 0.2126, 0.7152, 0.0722 } do
		local v = c[i] / 255
		sum += k * (if v <= 0.03928 then v / 12.92 else ((v + 0.055) / 1.055) ^ 2.4)
	end
	return sum
end
function Brands.contrast(a: Rgb, b: Rgb): number
	local x, y = light(a), light(b)
	return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05)
end

-- Rótulo de uma mercadoria: nome da marca na letra dela, com a cor da marca
-- sobre a cor de apoio. Sem contraste para ler, a letra vira preta ou branca.
export type Label = { text: string, font: string, ink: Rgb, paper: Rgb }
function Brands.label(product: any): Label?
	local name = Brands.nameOf(product)
	local p = name and Brands.PACKAGING[name]
	if not p then
		return nil
	end
	local ink: Rgb = p.main
	if Brands.contrast(ink, p.accent) < 3 then
		local dark: Rgb, white: Rgb = { 24, 24, 28 }, { 255, 255, 255 }
		ink = if Brands.contrast(dark, p.accent) > Brands.contrast(white, p.accent)
			then dark
			else white
	end
	return { text = name :: string, font = p.font, ink = ink, paper = p.accent }
end

-- Embalagem de um produto: cor da marca e, se houver, a marca do rótulo.
function Brands.packaging(product: any): (Rgb?, Rgb?, string?)
	if product.segment == "acai" then
		local b = Brands.LIST.bigacai
		return b.main, b.accent, b.id
	end
	local name = Brands.nameOf(product)
	local p = name and Brands.PACKAGING[name]
	if p then
		return p.main, p.accent, nil
	end
	return nil, nil, nil
end

return table.freeze(Brands)
