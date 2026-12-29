--!strict
--[[
	Vagas comerciais: preço de cada desbloqueio e capacidade de clientes.
	ÚNICO lugar para rebalancear. A curva 1 a 40 foi aprovada pelo Breno em
	2026-12-29 (docs/PARKING_CURVE.md); não mudar sem falar com ele.
]]

local ParkingSpots = {}

-- PRICES[n] = preço da n-ésima vaga.
ParkingSpots.PRICES = {
	1_000,
	2_000,
	5_000,
	11_000,
	12_000,
	13_000,
	16_000,
	19_000,
	24_000,
	31_000,
	39_000,
	50_000,
	63_000,
	76_000,
	91_000,
	110_000,
	130_000,
	150_000,
	160_000,
	180_000,
	200_000,
	220_000,
	250_000,
	270_000,
	280_000,
	300_000,
	310_000,
	330_000,
	340_000,
	400_000,
	460_000,
	530_000,
	610_000,
	710_000,
	730_000,
	950_000,
	1_000_000,
	1_100_000,
	7_900_000,
	14_000_000,
}

-- Depois da tabela: cada vaga custa GROWTH vezes a anterior, com dois
-- algarismos significativos, até MAX_PRICE. Não há limite de quantidade.
ParkingSpots.GROWTH = 1.1
ParkingSpots.MAX_PRICE = 1_000_000_000

-- Clientes simultâneos: sem vaga, por vaga funcionando e teto por
-- empreendimento (ampliar só depois de medir o desempenho).
ParkingSpots.BASE_CUSTOMERS = 3
ParkingSpots.CUSTOMERS_PER_SPOT = 5
ParkingSpots.MAX_CUSTOMERS = 200

return ParkingSpots
