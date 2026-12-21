--!strict
--[[
	Missions: missões de introdução da loja (V0.3e), uma de cada vez, em ordem.
	Cada missão lê um número do perfil (ver MissionLogic.measure) e paga uma
	recompensa em $ na carteira pessoal quando chega ao alvo.
]]

export type Mission = {
	id: string,
	metric: string,
	target: number,
	reward: number,
	icon: string,
}

local Missions = {}

Missions.LIST = table.freeze({
	{ id = "first_order", metric = "orders", target = 1, reward = 250, icon = "🚚" },
	{ id = "stock_display", metric = "onDisplay", target = 1, reward = 250, icon = "📦" },
	{ id = "open_store", metric = "customers", target = 1, reward = 300, icon = "🏪" },
	{ id = "first_sale", metric = "sales", target = 1, reward = 500, icon = "💰" },
	{ id = "sales_25", metric = "sales", target = 25, reward = 1_000, icon = "🧾" },
	{ id = "revenue_1000", metric = "revenue", target = 1_000, reward = 1_500, icon = "📈" },
	{ id = "level_3", metric = "level", target = 3, reward = 2_500, icon = "⭐" },
	{ id = "units_500", metric = "units", target = 500, reward = 4_000, icon = "🛒" },
	{ id = "rating_45", metric = "goodRating", target = 1, reward = 5_000, icon = "🏆" },
} :: { Mission })

return table.freeze(Missions)
