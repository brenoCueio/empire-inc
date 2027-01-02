--!strict
--[[
	Missions: objetivos opcionais de Bônus e Conquistas. Todos contam ao mesmo
	tempo; nenhum é obrigatório nem fica preso na tela. Cada um lê um número do
	perfil (ver MissionLogic.measure) e paga uma vez, em $, ao chegar ao alvo.
	Nunca diamantes (regra do dono).

	`tab` é a aba: goals (primeiros passos), challenges (metas de venda e
	gestão) ou achievements (marcos do império).

	Os ids e os textos "mission.<id>" vêm das antigas missões em sequência e não
	mudam: o pagamento usa o id. Só acrescentar no FIM: perfis antigos guardam a
	posição na lista.
]]

export type Mission = {
	id: string,
	metric: string,
	target: number,
	reward: number,
	icon: string,
	tab: string,
}

local Missions = {}

Missions.TABS = table.freeze({ "goals", "challenges", "achievements" })

Missions.LIST = table.freeze({
	{
		id = "first_order",
		metric = "orders",
		target = 1,
		reward = 250,
		icon = "🚚",
		tab = "goals",
	},
	{
		id = "stock_display",
		metric = "onDisplay",
		target = 1,
		reward = 250,
		icon = "📦",
		tab = "goals",
	},
	{
		id = "open_store",
		metric = "customers",
		target = 1,
		reward = 300,
		icon = "🏪",
		tab = "goals",
	},
	{ id = "first_sale", metric = "sales", target = 1, reward = 500, icon = "💰", tab = "goals" },
	{
		id = "sales_25",
		metric = "sales",
		target = 25,
		reward = 1_000,
		icon = "🧾",
		tab = "challenges",
	},
	{
		id = "revenue_1000",
		metric = "revenue",
		target = 1_000,
		reward = 1_500,
		icon = "📈",
		tab = "challenges",
	},
	{ id = "level_3", metric = "level", target = 3, reward = 2_500, icon = "⭐", tab = "goals" },
	{
		id = "units_500",
		metric = "units",
		target = 500,
		reward = 4_000,
		icon = "🛒",
		tab = "challenges",
	},
	{
		id = "rating_45",
		metric = "goodRating",
		target = 1,
		reward = 5_000,
		icon = "🏆",
		tab = "challenges",
	},
	{
		id = "brand_name",
		metric = "brand",
		target = 1,
		reward = 1_000,
		icon = "🏷",
		tab = "goals",
	},
	{
		id = "first_campaign",
		metric = "campaigns",
		target = 1,
		reward = 1_500,
		icon = "📣",
		tab = "challenges",
	},
	{ id = "staff_3", metric = "staff", target = 3, reward = 3_000, icon = "👥", tab = "goals" },
	{
		id = "first_contract",
		metric = "contracts",
		target = 1,
		reward = 3_000,
		icon = "📝",
		tab = "challenges",
	},
	{
		id = "second_segment",
		metric = "segments",
		target = 2,
		reward = 5_000,
		icon = "🏬",
		tab = "goals",
	},
	{
		id = "profit_10k",
		metric = "profit",
		target = 10_000,
		reward = 5_000,
		icon = "📊",
		tab = "challenges",
	},
	{
		id = "level_6",
		metric = "level",
		target = 6,
		reward = 12_000,
		icon = "⭐",
		tab = "achievements",
	},
	{
		id = "fleet_2",
		metric = "fleet",
		target = 2,
		reward = 8_000,
		icon = "🚚",
		tab = "challenges",
	},
	{
		id = "built_200",
		metric = "items",
		target = 200,
		reward = 20_000,
		icon = "🏗",
		tab = "achievements",
	},
	{
		id = "segments_4",
		metric = "segments",
		target = 4,
		reward = 25_000,
		icon = "🏙",
		tab = "achievements",
	},
	{
		id = "profit_100k",
		metric = "profit",
		target = 100_000,
		reward = 40_000,
		icon = "💼",
		tab = "achievements",
	},
	{
		id = "level_10",
		metric = "level",
		target = 10,
		reward = 60_000,
		icon = "👑",
		tab = "achievements",
	},
	-- Diretriz de 2027-01-01 (Bônus e Conquistas).
	{
		id = "customers_100",
		metric = "customers",
		target = 100,
		reward = 1_500,
		icon = "👥",
		tab = "challenges",
	},
	{
		id = "first_parking",
		metric = "spots",
		target = 1,
		reward = 500,
		icon = "🚗",
		tab = "goals",
	},
	{ id = "floor_2", metric = "floors", target = 2, reward = 1_000, icon = "🏢", tab = "goals" },
	{ id = "first_hire", metric = "staff", target = 1, reward = 500, icon = "👤", tab = "goals" },
	{
		id = "sales_1000",
		metric = "sales",
		target = 1_000,
		reward = 10_000,
		icon = "🧾",
		tab = "challenges",
	},
	{
		id = "segments_3",
		metric = "segments",
		target = 3,
		reward = 10_000,
		icon = "🏬",
		tab = "achievements",
	},
	{
		id = "first_mall",
		metric = "mall",
		target = 1,
		reward = 5_000,
		icon = "🏬",
		tab = "achievements",
	},
} :: { Mission })

return table.freeze(Missions)
