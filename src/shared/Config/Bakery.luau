--!strict
--[[
	Bakery: padaria com produção própria (diretriz 2027-01-01, seções 7 e 14).

	Uma FORNADA (batch) gasta ingredientes que estão no forno, leva `seconds` e
	rende exatamente uma caixa do produto (Products.unitsPerBox). Ela sai na mão
	do jogador ou do padeiro e vai à vitrine ou ao depósito, como qualquer caixa.
	Os preços de venda são os tabelados em Products (refPrice); aqui não há preço.

	Receita nova: some uma linha em RECIPES. Produto novo entra em Products;
	ingrediente novo também, com a chave em CAP. BakeryLogicSpec confere tudo.
]]

export type Recipe = {
	id: string, -- o produto que sai
	group: string, -- categoria no painel (GROUPS)
	seconds: number,
	needs: { [string]: number }, -- g ou unidades por fornada
}
export type Oven = {
	slots: number, -- fornadas ao mesmo tempo
	speed: number, -- 1 = tempo da receita
	groups: { [string]: boolean }, -- o que assa
}

local Bakery = {}

Bakery.BUSINESS = "bakery"
Bakery.GROUPS = table.freeze({ "bread", "savory", "sweet" })

-- Peças que já existiam no catálogo. O forno industrial continua servindo
-- também os kits de pratos do restaurante (Store.DISPLAYS).
Bakery.OVENS = table.freeze({
	oven_industrial = table.freeze({
		slots = 2,
		speed = 1,
		groups = table.freeze({ bread = true, savory = true, sweet = true }),
	}),
	-- A lenha: uma fornada por vez, mais rápida, sem doces.
	pizza_oven = table.freeze({
		slots = 1,
		speed = 1.25,
		groups = table.freeze({ bread = true, savory = true }),
	}),
} :: { [string]: Oven })

Bakery.RECIPES = table.freeze({
	{
		id = "bake_roll",
		group = "bread",
		seconds = 45,
		needs = { bk_flour = 2000, bk_yeast = 40, bk_butter = 100, bk_sugar = 50 },
	},
	{
		id = "bake_baguette",
		group = "bread",
		seconds = 60,
		needs = { bk_flour = 3000, bk_yeast = 60, bk_butter = 100 },
	},
	{
		id = "croissant",
		group = "bread",
		seconds = 70,
		needs = { bk_flour = 1000, bk_yeast = 30, bk_butter = 500, bk_egg = 2, bk_sugar = 50 },
	},
	{
		id = "cheese_bread",
		group = "savory",
		seconds = 50,
		needs = { bk_starch = 1000, cheese = 20, bk_egg = 6, bk_butter = 100 },
	},
	{
		id = "bake_sausage_roll",
		group = "savory",
		seconds = 60,
		needs = { bk_flour = 1000, bk_yeast = 30, sausage = 12, bk_butter = 50, bk_egg = 2 },
	},
	{
		id = "bake_sweet_roll",
		group = "sweet",
		seconds = 60,
		needs = {
			bk_flour = 1000,
			bk_yeast = 40,
			bk_sugar = 300,
			bk_butter = 150,
			bk_egg = 4,
			milk_powder = 80,
		},
	},
	{
		id = "bake_cookie",
		group = "sweet",
		seconds = 55,
		needs = {
			bk_flour = 1000,
			bk_sugar = 500,
			bk_butter = 500,
			bk_egg = 6,
			bk_chocolate = 400,
		},
	},
	{
		id = "bake_cake",
		group = "sweet",
		seconds = 110,
		needs = {
			bk_flour = 1500,
			bk_yeast = 50,
			bk_sugar = 1200,
			bk_butter = 500,
			bk_egg = 18,
			bk_chocolate = 500,
		},
	},
} :: { Recipe })

-- Quanto cabe de cada ingrediente num forno (g ou unidades). Queijo, salsicha
-- e leite em pó são os mesmos da lanchonete e da açaiteria.
Bakery.CAP = table.freeze({
	bk_flour = 20000,
	bk_yeast = 1000,
	bk_butter = 5000,
	bk_egg = 180,
	bk_sugar = 5000,
	bk_starch = 10000,
	bk_chocolate = 5000,
	cheese = 160,
	sausage = 80,
	milk_powder = 2000,
} :: { [string]: number })

-- O padeiro para de assar um produto quando já há esta quantidade de fornadas
-- dele (vitrine, depósito, mãos e fornos): menos pão vencido.
Bakery.TARGET = 3

return table.freeze(Bakery)
