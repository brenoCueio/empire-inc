--!strict
--[[
	ProgressionSim: simulador de progressão por estacionamento (diretriz
	§4 de 2026-12-29, docs/PARKING_CURVE.md). Módulo PURO.

	Modelo agregado, calibrado com a simulação real da loja (ShopLogic, ver
	EconomySimSpec): uma loja inicial bem abastecida rende ~$450–600 por
	hora para cada cliente simultâneo ocupado. A capacidade vem das vagas
	(3 pedestres; 5 por vaga). Por hora jogada:

	  lucro = capacidade × ocupação × valor por vaga-hora × multiplicador
	  - parte vai para o resto da empresa (gôndolas, equipe, decoração);
	  - o resto junta para a próxima vaga, comprada assim que der.

	O valor por vaga-hora cresce devagar com a experiência acumulada
	(segmentos de ticket maior, preço e organização melhores). Tudo isso é
	hipótese de balanceamento e está nos parâmetros abaixo para ajustar
	depois dos testes com jogadores.
]]

local ProgressionSim = {}

export type Profile = {
	name: string,
	hoursPerDay: number,
	-- Fração da capacidade ocupada em média (gestão do jogador).
	occupancy: number,
	-- Fração do lucro gasta no resto da empresa (não vai para vagas).
	reinvest: number,
	-- Multiplicador de lucro (VIP, passes); 1 = jogador grátis.
	multiplier: number,
}

ProgressionSim.START_CAPACITY = 3
ProgressionSim.PER_SPOT = 5
ProgressionSim.MAX_SPOTS = 40
-- Valor de uma vaga-hora ocupada no começo e o quanto cresce com as horas
-- jogadas: V(h) = BASE × (1 + GROWTH × log10(1 + h / 5)).
ProgressionSim.VALUE_BASE = 500
ProgressionSim.VALUE_GROWTH = 0.6
-- Dinheiro que sobra para as vagas depois de montar a loja inicial
-- (começa com $5.000; ~$3.000 viram gôndolas e caixa).
ProgressionSim.START_SAVINGS = 2000

-- Perfis de referência da diretriz (jogador grátis casual/frequente/
-- eficiente, VIP e quem compra multiplicadores).
ProgressionSim.PROFILES = {
	free15 = {
		name = "Grátis, 15 min/dia",
		hoursPerDay = 0.25,
		occupancy = 0.7,
		reinvest = 0.35,
		multiplier = 1,
	},
	free1h = {
		name = "Grátis, 1 h/dia",
		hoursPerDay = 1,
		occupancy = 0.7,
		reinvest = 0.35,
		multiplier = 1,
	},
	free4h = {
		name = "Grátis, 4 h/dia",
		hoursPerDay = 4,
		occupancy = 0.7,
		reinvest = 0.35,
		multiplier = 1,
	},
	casual1h = {
		name = "Grátis casual, 1 h/dia",
		hoursPerDay = 1,
		occupancy = 0.55,
		reinvest = 0.4,
		multiplier = 1,
	},
	efficient1h = {
		name = "Grátis eficiente, 1 h/dia",
		hoursPerDay = 1,
		occupancy = 0.85,
		reinvest = 0.3,
		multiplier = 1,
	},
	vip1h = {
		name = "VIP (+25%), 1 h/dia",
		hoursPerDay = 1,
		occupancy = 0.7,
		reinvest = 0.35,
		multiplier = 1.25,
	},
	boost1h = {
		name = "Multiplicadores (+60%), 1 h/dia",
		hoursPerDay = 1,
		occupancy = 0.7,
		reinvest = 0.35,
		multiplier = 1.6,
	},
} :: { [string]: Profile }

function ProgressionSim.capacity(spots: number): number
	if spots <= 0 then
		return ProgressionSim.START_CAPACITY
	end
	return ProgressionSim.PER_SPOT * math.min(spots, ProgressionSim.MAX_SPOTS)
end

function ProgressionSim.valuePerSlotHour(hoursPlayed: number): number
	return ProgressionSim.VALUE_BASE
		* (1 + ProgressionSim.VALUE_GROWTH * math.log10(1 + hoursPlayed / 5))
end

-- Ocupação média: com poucas vagas a procura sobra e a loja vive cheia;
-- com muitas, depende da gestão (profile.occupancy).
function ProgressionSim.occupancy(profile: Profile, capacity: number): number
	return profile.occupancy + (1 - profile.occupancy) * math.exp(-capacity / 15)
end

-- Dinheiro por hora que sobra para vagas com `spots` vagas.
function ProgressionSim.savingsPerHour(profile: Profile, spots: number, hoursPlayed: number): number
	local capacity = ProgressionSim.capacity(spots)
	return capacity
		* ProgressionSim.occupancy(profile, capacity)
		* ProgressionSim.valuePerSlotHour(hoursPlayed)
		* profile.multiplier
		* (1 - profile.reinvest)
end

export type Result = {
	-- Dia (1 = primeiro dia) em que cada vaga foi comprada; nil = não chegou.
	dayOf: { [number]: number },
	-- Vagas ao fim de cada dia.
	spotsOnDay: { [number]: number },
}

-- Joga `days` dias em passos de 1 minuto de jogo.
function ProgressionSim.run(profile: Profile, prices: { number }, days: number): Result
	local dayOf: { [number]: number } = {}
	local spotsOnDay: { [number]: number } = {}
	local spots, savings, played = 0, ProgressionSim.START_SAVINGS, 0
	local minutesPerDay = math.floor(profile.hoursPerDay * 60 + 0.5)
	for day = 1, days do
		for _ = 1, minutesPerDay do
			savings += ProgressionSim.savingsPerHour(profile, spots, played) / 60
			played += 1 / 60
			while spots < #prices and savings >= prices[spots + 1] do
				savings -= prices[spots + 1]
				spots += 1
				dayOf[spots] = day
			end
		end
		spotsOnDay[day] = spots
	end
	return { dayOf = dayOf, spotsOnDay = spotsOnDay }
end

-- Compra em ordem uma lista de preços com `share` do lucro (a mesma renda de
-- `run`, com as vagas crescendo junto). Devolve o dia de cada compra. Serve
-- para as expansões do terreno, que saem da parte reinvestida na empresa.
function ProgressionSim.sideDays(
	profile: Profile,
	spotPrices: { number },
	prices: { number },
	share: number,
	days: number
): { [number]: number }
	local spotsOnDay = ProgressionSim.run(profile, spotPrices, days).spotsOnDay
	local out: { [number]: number } = {}
	local saved, n = 0, 0
	for day = 1, days do
		-- Tira o desconto de reinvestimento: aqui a conta é sobre o lucro todo.
		local perHour = ProgressionSim.savingsPerHour(
			profile,
			spotsOnDay[day],
			day * profile.hoursPerDay
		) / (1 - profile.reinvest)
		saved += perHour * share * profile.hoursPerDay
		while n < #prices and saved >= prices[n + 1] do
			saved -= prices[n + 1]
			n += 1
			out[n] = day
		end
	end
	return out
end

-- Metas da diretriz para o jogador grátis de 1 h/dia: dia em que chega a
-- cada vaga (meio de cada faixa; 39 e 40 são conquista rara).
ProgressionSim.TARGETS = {
	{ spots = 3, day = 1 },
	{ spots = 6, day = 7 }, -- 1ª semana: 5 a 8
	{ spots = 10, day = 14 }, -- 2ª semana: 8 a 12
	{ spots = 15, day = 30 }, -- 1º mês: 12 a 18
	{ spots = 21, day = 60 }, -- 2º mês: 18 a 24
	{ spots = 26, day = 90 }, -- 3º mês: 24 a 29
	{ spots = 31, day = 120 }, -- 4º mês: 29 a 33
	{ spots = 34, day = 150 }, -- 5º mês: 33 a 36
	{ spots = 37, day = 180 }, -- 6º mês: 36 a 38
	{ spots = 38, day = 210 },
	{ spots = 39, day = 300 }, -- longo prazo
	{ spots = 40, day = 450 },
}

-- Dia-alvo de cada vaga (interpolação entre as metas).
function ProgressionSim.targetDay(spot: number): number
	local list = ProgressionSim.TARGETS
	if spot <= list[1].spots then
		return 1
	end
	for i = 2, #list do
		local a, b = list[i - 1], list[i]
		if spot <= b.spots then
			return a.day + (b.day - a.day) * (spot - a.spots) / (b.spots - a.spots)
		end
	end
	return list[#list].day
end

-- Arredonda para 2 algarismos significativos (preço "redondo").
function ProgressionSim.nice(value: number): number
	if value <= 0 then
		return 0
	end
	local magnitude = 10 ^ math.max(0, math.floor(math.log10(value)) - 1)
	return math.floor(value / magnitude + 0.5) * magnitude
end

-- Curva proposta: as 3 primeiras fixas; da 4ª em diante, o preço é o que o
-- jogador de referência junta entre o dia-alvo da vaga anterior e o dela.
function ProgressionSim.designPrices(profile: Profile, fixed: { number }): { number }
	local prices = table.clone(fixed)
	for n = #fixed + 1, ProgressionSim.MAX_SPOTS do
		local fromDay, toDay = ProgressionSim.targetDay(n - 1), ProgressionSim.targetDay(n)
		local startHours = fromDay * profile.hoursPerDay
		local hours = (toDay - fromDay) * profile.hoursPerDay
		-- Valor médio da vaga-hora no intervalo (cresce devagar).
		local mid = startHours + hours / 2
		prices[n] = ProgressionSim.savingsPerHour(profile, n - 1, mid) * hours
	end
	-- Metas em degraus dão saltos de preço na troca de faixa; suaviza em
	-- escala logarítmica (média de 5 vizinhos) e arredonda.
	local smooth = table.clone(prices)
	for n = #fixed + 1, ProgressionSim.MAX_SPOTS do
		local sum, count = 0, 0
		for k = math.max(#fixed + 1, n - 2), math.min(ProgressionSim.MAX_SPOTS - 2, n + 2) do
			sum += math.log(prices[k])
			count += 1
		end
		smooth[n] = if n >= ProgressionSim.MAX_SPOTS - 1 then prices[n] else math.exp(sum / count)
	end
	for n = #fixed + 1, ProgressionSim.MAX_SPOTS do
		smooth[n] = ProgressionSim.nice(math.max(smooth[n], smooth[n - 1]))
	end
	return smooth
end

return ProgressionSim
