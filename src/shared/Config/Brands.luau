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
	["Aurel"] = { main = { 205, 164, 74 }, accent = { 40, 36, 44 } },
	["Bravana"] = { main = { 196, 52, 44 }, accent = { 250, 222, 120 } },
	["Brincalar"] = { main = { 250, 150, 40 }, accent = { 50, 120, 210 } },
	["Brisamar"] = { main = { 40, 150, 190 }, accent = { 240, 246, 250 } },
	["Brisol"] = { main = { 252, 200, 50 }, accent = { 220, 70, 50 } },
	["Dona Célia"] = { main = { 150, 40, 60 }, accent = { 250, 238, 214 } },
	["Escriba"] = { main = { 44, 62, 110 }, accent = { 240, 200, 80 } },
	["FarmaVida"] = { main = { 238, 244, 242 }, accent = { 30, 150, 110 } },
	["Fornalha"] = { main = { 176, 104, 50 }, accent = { 252, 226, 170 } },
	["Limpáx"] = { main = { 40, 110, 210 }, accent = { 250, 250, 250 } },
	["Ludo & Cia"] = { main = { 120, 80, 190 }, accent = { 250, 210, 70 } },
	["Lumarê"] = { main = { 236, 160, 180 }, accent = { 250, 246, 240 } },
	["Nortense"] = { main = { 30, 100, 80 }, accent = { 240, 214, 140 } },
	["Oca Viva"] = { main = { 120, 160, 60 }, accent = { 250, 244, 220 } },
	["Petuxa"] = { main = { 240, 120, 70 }, accent = { 60, 60, 70 } },
	["Pratávio"] = { main = { 84, 92, 104 }, accent = { 240, 190, 70 } },
	["Quintalzinho"] = { main = { 70, 150, 70 }, accent = { 252, 236, 160 } },
	["Traço"] = { main = { 36, 40, 48 }, accent = { 90, 200, 220 } },
	["Vitális"] = { main = { 150, 210, 200 }, accent = { 250, 250, 250 } },
} :: { [string]: { main: Rgb, accent: Rgb } })

-- Embalagem de um produto: cor da marca e, se houver, a marca do rótulo.
function Brands.packaging(product: any): (Rgb?, Rgb?, string?)
	if product.segment == "acai" then
		local b = Brands.LIST.bigacai
		return b.main, b.accent, b.id
	end
	local p = Brands.PACKAGING[product.brand or ""]
	if p then
		return p.main, p.accent, nil
	end
	return nil, nil, nil
end

return table.freeze(Brands)
