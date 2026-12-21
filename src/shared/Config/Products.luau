--!strict
--[[
	Products: mercadorias do centro de distribuição (V0.3). Ver docs/V0.3_PLAN.md.

	- Vendidas em CAIXAS com quantidade fixa de unidades (unitsPerBox).
	- boxCost: preço tabelado da caixa no centro de distribuição (inteiro, $).
	- refPrice: preço de referência de UMA unidade na loja (margem ~30%).
	- display: onde a unidade fica exposta na loja (V0.3c).
	- Mercadoria nunca aparece no estoque só pela compra: ela chega pela doca
	  (entrega do fornecedor nesta etapa; picape na V0.3b).

	Todos os números ficam aqui para ajustar sem mexer em código.
]]

export type Category = "drinks" | "grocery" | "produce" | "frozen"
export type Display = "shelf" | "fridge" | "freezer"

export type Product = {
	id: string,
	category: Category,
	icon: string,
	unitsPerBox: number,
	boxCost: number,
	refPrice: number,
	display: Display,
	perishMinutes: number?,
	unlockLevel: number,
}

local Products = {}

-- Empresa da V0.3 (conta "business:minimarket" no livro-caixa).
Products.BUSINESS_ID = "minimarket"
Products.BUSINESS_KIND = "Minimarket"

-- Entrega do fornecedor: +15% e 5 minutos até a doca (GDD, "não punir ninguém").
Products.DELIVERY_MARKUP_BP = 1500 -- pontos-base (1500 = 15%)
Products.DELIVERY_SECONDS = 300
Products.MAX_ORDER_BOXES = 48
Products.MAX_PENDING_LOTS = 8

-- Item de construção exigido para receber mercadoria: porta de garagem
-- industrial (na parede) com área de recebimento por dentro. A plataforma
-- antiga ("loading_dock") continua valendo para quem já construiu.
Products.DOCK_ITEM = "dock_door"
Products.DOCK_ITEMS = table.freeze({ dock_door = true, loading_dock = true })
-- Distância máxima (studs) do jogador até o item para pegar/guardar/repor.
Products.REACH = 12
-- Capacidade de armazenamento (caixas) de cada item de construção.
Products.STORAGE = table.freeze({
	pallet_rack = 24,
	pallet = 6,
})

Products.CATEGORIES = table.freeze({ "drinks", "grocery", "produce", "frozen" })

Products.LIST = table.freeze({
	-- Bebidas
	{
		id = "soda_can",
		category = "drinks",
		icon = "🥤",
		unitsPerBox = 12,
		boxCost = 50,
		refPrice = 6,
		display = "fridge",
		unlockLevel = 1,
	},
	{
		id = "water_bottle",
		category = "drinks",
		icon = "💧",
		unitsPerBox = 12,
		boxCost = 25,
		refPrice = 3,
		display = "fridge",
		unlockLevel = 1,
	},
	{
		id = "juice_box",
		category = "drinks",
		icon = "🧃",
		unitsPerBox = 12,
		boxCost = 67,
		refPrice = 8,
		display = "fridge",
		unlockLevel = 1,
	},
	-- Mercearia
	{
		id = "rice_bag",
		category = "grocery",
		icon = "🍚",
		unitsPerBox = 10,
		boxCost = 175,
		refPrice = 25,
		display = "shelf",
		unlockLevel = 1,
	},
	{
		id = "pasta",
		category = "grocery",
		icon = "🍝",
		unitsPerBox = 20,
		boxCost = 84,
		refPrice = 6,
		display = "shelf",
		unlockLevel = 1,
	},
	{
		id = "cookies",
		category = "grocery",
		icon = "🍪",
		unitsPerBox = 24,
		boxCost = 84,
		refPrice = 5,
		display = "shelf",
		unlockLevel = 1,
	},
	-- Hortifrúti (estraga: V0.3c)
	{
		id = "bananas",
		category = "produce",
		icon = "🍌",
		unitsPerBox = 20,
		boxCost = 56,
		refPrice = 4,
		display = "shelf",
		perishMinutes = 10,
		unlockLevel = 1,
	},
	{
		id = "apples",
		category = "produce",
		icon = "🍎",
		unitsPerBox = 20,
		boxCost = 42,
		refPrice = 3,
		display = "shelf",
		perishMinutes = 10,
		unlockLevel = 1,
	},
	{
		id = "tomatoes",
		category = "produce",
		icon = "🍅",
		unitsPerBox = 20,
		boxCost = 70,
		refPrice = 5,
		display = "shelf",
		perishMinutes = 10,
		unlockLevel = 1,
	},
	-- Congelados
	{
		id = "ice_cream",
		category = "frozen",
		icon = "🍨",
		unitsPerBox = 8,
		boxCost = 101,
		refPrice = 18,
		display = "freezer",
		unlockLevel = 1,
	},
	{
		id = "frozen_pizza",
		category = "frozen",
		icon = "🍕",
		unitsPerBox = 8,
		boxCost = 134,
		refPrice = 24,
		display = "freezer",
		unlockLevel = 1,
	},
	{
		id = "frozen_fries",
		category = "frozen",
		icon = "🍟",
		unitsPerBox = 10,
		boxCost = 98,
		refPrice = 14,
		display = "freezer",
		unlockLevel = 1,
	},
} :: { Product })

local byId: { [string]: Product } = {}
for _, p in Products.LIST do
	byId[p.id] = p
end

function Products.get(id: string): Product?
	return byId[id]
end

return table.freeze(Products)
