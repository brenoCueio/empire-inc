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
	-- Fila 27: objetivos de médio e longo prazo (só acrescentar no fim:
	-- o perfil guarda o índice da missão atual).
	{ id = "brand_name", metric = "brand", target = 1, reward = 1_000, icon = "🏷" },
	{ id = "first_campaign", metric = "campaigns", target = 1, reward = 1_500, icon = "📣" },
	{ id = "staff_3", metric = "staff", target = 3, reward = 3_000, icon = "👥" },
	{ id = "first_contract", metric = "contracts", target = 1, reward = 3_000, icon = "📝" },
	{ id = "second_segment", metric = "segments", target = 2, reward = 5_000, icon = "🏬" },
	{ id = "profit_10k", metric = "profit", target = 10_000, reward = 5_000, icon = "📊" },
	{ id = "level_6", metric = "level", target = 6, reward = 12_000, icon = "⭐" },
	{ id = "fleet_2", metric = "fleet", target = 2, reward = 8_000, icon = "🚚" },
	{ id = "built_200", metric = "items", target = 200, reward = 20_000, icon = "🏗" },
	{ id = "segments_4", metric = "segments", target = 4, reward = 25_000, icon = "🏙" },
	{ id = "profit_100k", metric = "profit", target = 100_000, reward = 40_000, icon = "💼" },
	{ id = "level_10", metric = "level", target = 10, reward = 60_000, icon = "👑" },
} :: { Mission })

return table.freeze(Missions)
