--!strict
--[[
	Estate: território de cada jogador (parcelas, andares, preços e limites).

	Cada jogador tem um território exclusivo de PARCELS x PARCELS parcelas.
	Só a parcela central começa liberada; o resto é comprado com $ (anel do
	meio) ou liberado por Game Pass (anel externo). Tudo aqui é ajustável sem
	mexer em código. Ver GDD, "Território e expansão por parcelas".
	Módulo PURO.
]]

local Estate = {}

-- Grade
Estate.CELL = 4 -- studs por célula de construção
Estate.PARCEL_CELLS = 20 -- células por lado de uma parcela (80 studs)
Estate.PARCELS = 5 -- parcelas por lado do território (5 x 5 = 25)
Estate.CENTER = 2 -- índice da parcela central (0..PARCELS-1)

-- Tipos de parcela pelo anel (distância à central): 0 grátis, 1 $, 2 premium
export type Tier = "free" | "cash" | "premium"
Estate.TIER_BY_RING = { [0] = "free", [1] = "cash", [2] = "premium" } :: { [number]: Tier }

-- Preço da N-ésima parcela comprada com $ (sobe a cada compra).
Estate.CASH_PARCEL_PRICES = { 7_500, 12_000, 20_000, 32_000, 50_000, 75_000, 110_000, 160_000 }
-- Parcelas compradas com $ precisam encostar (lado a lado) numa já liberada.
Estate.REQUIRE_ADJACENT = true

-- Game Passes de expansão premium: quais parcelas cada um libera ("px,pz").
-- Anel externo em sentido horário a partir do canto (0,0), dividido em 2.
Estate.PREMIUM_PARCEL_PASSES = {
	expansionI = { "0,0", "1,0", "2,0", "3,0", "4,0", "4,1", "4,2", "4,3" },
	expansionII = { "4,4", "3,4", "2,4", "1,4", "0,4", "0,3", "0,2", "0,1" },
}

-- Andares (1 = térreo). Índice interno f = andar - 1.
Estate.MAX_FLOORS = 10
Estate.FREE_FLOORS = 1
Estate.FLOOR_HEIGHT = 12 -- studs entre andares
-- Preço para liberar cada andar com $ (um de cada vez, em ordem).
Estate.FLOOR_PRICES = {
	[2] = 15_000,
	[3] = 30_000,
	[4] = 55_000,
	[5] = 90_000,
	[6] = 140_000,
	[7] = 210_000,
}
-- Andares a partir daqui só com o Game Pass "skyscraper".
Estate.PREMIUM_FLOOR_FROM = 8
Estate.PREMIUM_FLOOR_PASS = "skyscraper"
-- Subsolos: reservado para o futuro (andares com índice negativo).
Estate.BASEMENT_FLOORS = 0

-- Limites de desempenho (10 jogadores com construções grandes).
Estate.MAX_ITEMS = 1500

function Estate.gridCells(): number
	return Estate.PARCELS * Estate.PARCEL_CELLS
end

function Estate.sizeStuds(): number
	return Estate.gridCells() * Estate.CELL
end

return Estate
