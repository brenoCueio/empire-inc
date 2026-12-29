--!strict
--[[
	Rewards: calendário mensal, sequência de 7 dias e limites (V50, P1).

	Tudo o que é valor fica aqui, num lugar só. Regra do dono: nada disto
	paga DIAMANTES (login, sequência, vendas, níveis e missões nunca pagam);
	RewardsSpec barra qualquer recompensa fora de KINDS.

	Tipos de recompensa:
	- cash     { minutes }   dinheiro equivalente a N minutos de loja no nível
	                         do jogador (nunca um valor solto que envelhece)
	- item     { id | pool } móvel ou decoração, grátis na 1ª colocação
	- goods    { id, boxes } caixas de mercadoria na área de recebimento
	- delivery { n }         próximas entregas sem a taxa do fornecedor
	- boost    { pct, minutes } mais movimento; só conta com a empresa aberta

	Qual recompensa vale num dia, na ordem:
	1. EXACT["AAAA-MM-DD"]   uma data específica (calendários futuros)
	2. YEARLY["MM-DD"]       a mesma data todo ano
	3. LAST_DAY              último dia do mês (28, 29, 30 ou 31)
	4. TEMPLATE[dia]         o padrão, que renova sozinho todo mês
	Módulo PURO.
]]

export type Reward = {
	kind: string,
	minutes: number?,
	amount: number?, -- valor exato (só códigos, campanhas e envios do painel)
	id: string?,
	pool: string?,
	n: number?,
	boxes: number?,
	pct: number?,
	big: boolean?, -- grande prêmio: destaque no painel
}

local Rewards = {}

-- Virada do dia num horário só para todos os servidores: meia-noite de
-- Brasília (UTC-3).
Rewards.UTC_OFFSET_HOURS = -3

Rewards.KINDS = table.freeze({
	cash = true,
	item = true,
	goods = true,
	delivery = true,
	boost = true,
}) :: { [string]: boolean }

-- Dinheiro por minuto usado em "minutes". A loja inicial rende cerca de $600
-- por hora (EconomySimSpec); cresce com o nível e para de crescer no teto.
Rewards.CASH_PER_MINUTE = 10
Rewards.CASH_LEVEL_GROWTH = 0.15
Rewards.CASH_LEVEL_CAP = 40
-- Emissão máxima por dia (calendário + sequência), em minutos de loja.
Rewards.DAILY_CASH_CAP_MINUTES = 60

Rewards.INVENTORY_MAX = 60 -- presentes guardados; o que passa fica pendente
Rewards.HISTORY_MAX = 90
Rewards.FREE_DELIVERIES_MAX = 10
Rewards.BOOST_MAX_PCT = 50
Rewards.BOOST_MAX_SECONDS = 2 * 3600

-- Itens sorteados pela data (não por sorte do jogador: no mesmo dia todos
-- recebem o mesmo). Pisos e paredes ficam de fora: a troca parede -> janela
-- devolve valor e um presente não pode virar dinheiro.
Rewards.POOLS = table.freeze({
	small = table.freeze({
		"plant_big",
		"floor_lamp",
		"bean_bag",
		"bonsai_table",
		"balloon_bunch",
		"wall_lamp",
		"globe_stand",
		"gumball_machine",
		"menu_board",
		"flower_bed",
		"hanging_plant",
		"rocking_chair",
	}),
	medium = table.freeze({
		"aquarium",
		"arcade_cabinet",
		"fountain",
		"pergola",
		"popcorn_cart",
		"neon_arrow",
		"vertical_garden",
		"flower_clock",
		"disco_ball",
		"coffee_cart",
		"garden_arch",
		"pond",
	}),
	large = table.freeze({
		"jukebox",
		"claw_machine",
		"lion_statue",
		"photo_booth",
		"wall_fountain",
		"mini_carousel",
		"food_truck",
		"ferris_wheel",
		"clock_tower_mini",
		"giant_hourglass",
		"video_wall",
		"hot_air_balloon",
	}),
}) :: { [string]: { string } }

local function cash(minutes: number): Reward
	return { kind = "cash", minutes = minutes }
end
local function item(pool: string, big: boolean?): Reward
	return { kind = "item", pool = pool, n = 1, big = big }
end
local function goods(id: string, boxes: number): Reward
	return { kind = "goods", id = id, boxes = boxes }
end
local function delivery(n: number): Reward
	return { kind = "delivery", n = n }
end
local function boost(pct: number, minutes: number): Reward
	return { kind = "boost", pct = pct, minutes = minutes }
end

-- Padrão de todo mês, dia 1 a 31. Meses curtos usam só o começo.
Rewards.TEMPLATE = table.freeze({
	cash(15),
	goods("soda_can", 2),
	cash(10),
	item("small"),
	cash(12),
	delivery(1),
	item("medium", true),
	cash(12),
	goods("pasta", 2),
	boost(20, 15),
	cash(15),
	item("small"),
	cash(12),
	item("medium", true),
	cash(20),
	goods("rice_bag", 2),
	delivery(1),
	cash(15),
	item("small"),
	boost(20, 20),
	item("medium", true),
	cash(15),
	goods("cookies", 3),
	cash(15),
	delivery(2),
	item("small"),
	cash(18),
	item("medium", true),
	cash(20),
	boost(25, 20),
	cash(20),
}) :: { Reward }

Rewards.LAST_DAY = item("large", true)

-- A mesma data todo ano (mês-dia).
Rewards.YEARLY = table.freeze({
	["01-01"] = { kind = "item", id = "giant_hourglass", n = 1, big = true } :: Reward,
	["12-24"] = { kind = "item", id = "gift_pile", n = 2, big = true } :: Reward,
	["12-25"] = { kind = "item", id = "christmas_tree", n = 1, big = true } :: Reward,
}) :: { [string]: Reward }

-- Uma data só, "AAAA-MM-DD". Para programar um mês inteiro, liste os dias.
Rewards.EXACT = table.freeze({}) :: { [string]: Reward }

-- Sequência de 7 dias: um conjunto por ciclo, em rodízio. Cada dia pode ter
-- mais de uma recompensa.
Rewards.STREAK_SETS = table.freeze({
	table.freeze({
		{ cash(10) },
		{ cash(12) },
		{ item("small") },
		{ delivery(1), cash(5) },
		{ cash(20) },
		{ cash(25) },
		{ boost(25, 30), item("large", true) },
	}),
	table.freeze({
		{ cash(10) },
		{ goods("cookies", 2) },
		{ cash(15) },
		{ delivery(2) },
		{ item("small") },
		{ cash(25) },
		{ cash(30), item("large", true) },
	}),
}) :: { { { Reward } } }

return Rewards
