--!strict
--[[
	Estate: território de cada jogador (parcelas, andares, preços e limites).

	Cada jogador tem um território exclusivo de PARCELS x PARCELS parcelas.
	Coordenadas LOCAIS do território: a fileira pz = 0 é a da FRENTE (encosta
	na calçada e na rua); pz cresce para os fundos; px vai da esquerda para a
	direita de quem olha da rua para o terreno... (ver City.localToWorld).
	A parcela inicial é a do meio da frente, ligada à rua desde o começo. As
	compras com $ crescem para os lados e para os fundos; as premium ficam nas
	laterais e no fundo, sem bloquear o acesso. Tudo aqui é ajustável sem
	mexer em código. Ver GDD, "Território e expansão por parcelas".
	Módulo PURO.
]]

local Estate = {}

-- Grade
Estate.CELL = 4 -- studs por célula de construção
Estate.PARCEL_CELLS = 20 -- células por lado de uma parcela (80 studs)
Estate.PARCELS = 5 -- parcelas por lado do território (5 x 5 = 25)
-- Parcela inicial (grátis): meio da fileira da frente, ligada à rua.
Estate.START_PX = 2
Estate.START_PZ = 0

-- Tipo de cada parcela. Linha 1 = frente (rua); coluna 1 = esquerda.
-- S = inicial grátis, C = compra com $, P = premium (Game Pass).
export type Tier = "free" | "cash" | "premium"
Estate.TIER_MAP = {
	"PCSCP", -- frente: entrada de clientes, estacionamento e docas
	"PCCCP",
	"PCCCP",
	"PCCCP",
	"PPPPP", -- fundos
}

-- Preço da N-ésima parcela comprada com $ (sobe a cada compra; 11 parcelas).
Estate.CASH_PARCEL_PRICES = {
	7_500,
	12_000,
	20_000,
	32_000,
	50_000,
	75_000,
	110_000,
	160_000,
	230_000,
	320_000,
	450_000,
}
-- Parcelas compradas com $ precisam encostar (lado a lado) numa já liberada.
Estate.REQUIRE_ADJACENT = true

-- Game Passes de expansão premium: quais parcelas cada um libera ("px,pz").
-- I = as duas laterais (8 parcelas); II = a fileira do fundo (5 parcelas).
Estate.PREMIUM_PARCEL_PASSES = {
	expansionI = { "0,0", "0,1", "0,2", "0,3", "4,0", "4,1", "4,2", "4,3" },
	expansionII = { "0,4", "1,4", "2,4", "3,4", "4,4" },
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
-- Subsolos (andares com índice negativo). As regras já aceitam, mas ligar aqui
-- depende do chão recortado e do perfil novo: ver docs/BASEMENT_PLAN.md.
Estate.BASEMENT_FLOORS = 0

-- Limites do terreno. Medidas e contas: docs/ITEM_LIMIT.md.
-- MAX_ITEMS protege o salvamento: cheio, o perfil fica bem abaixo do máximo de
-- uma chave do Roblox (4 MB), mesmo com todas as peças pintadas.
-- MAX_PARTS protege o aparelho: são as peças 3D que o dono sempre carrega. É o
-- que pesa de verdade (um piso usa 2, um caixa usa 33).
-- Baixar um destes números nunca tira o que já foi construído: só impede pôr
-- mais.
Estate.MAX_ITEMS = 10_000
Estate.MAX_PARTS = 50_000

function Estate.gridCells(): number
	return Estate.PARCELS * Estate.PARCEL_CELLS
end

function Estate.sizeStuds(): number
	return Estate.gridCells() * Estate.CELL
end

return Estate
