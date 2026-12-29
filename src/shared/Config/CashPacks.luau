--!strict
--[[
	CashPacks: pacotes de dinheiro (DIRETRIZ_2026-12-29_INFRA §12).
	Valor fixo e exato, sem bônus escondido. `productId` 0 = produto ainda não
	criado: só existe a compra simulada na TESTE. `robux` é sugestão; com o
	produto criado, o preço mostrado é o oficial do Roblox.
	`minSpots`: só vende a partir dessa vaga (proposta do estudo em
	docs/CASH_PACKS.md, esperando a decisão do Breno).
	`main` marca os quatro pacotes pedidos pelo Breno. Módulo PURO.
]]

local CashPacks = {}

export type Pack = {
	id: string,
	amount: number,
	robux: number,
	productId: number,
	main: boolean,
	art: string,
	minSpots: number?,
}

CashPacks.BIG_MIN_SPOTS = 10

CashPacks.LIST = {
	{ id = "cash_5k", amount = 5000, robux = 19, productId = 0, main = true, art = "notes" },
	{ id = "cash_10k", amount = 10000, robux = 29, productId = 0, main = true, art = "stack" },
	{ id = "cash_50k", amount = 50000, robux = 119, productId = 0, main = true, art = "case" },
	{ id = "cash_100k", amount = 100000, robux = 199, productId = 0, main = false, art = "cases" },
	{
		id = "cash_500k",
		amount = 500000,
		robux = 799,
		productId = 0,
		main = false,
		art = "safe",
		minSpots = CashPacks.BIG_MIN_SPOTS,
	},
	{
		id = "cash_1m",
		amount = 1000000,
		robux = 1499,
		productId = 0,
		main = true,
		art = "gold",
		minSpots = CashPacks.BIG_MIN_SPOTS,
	},
} :: { Pack }

function CashPacks.get(id: string): Pack?
	for _, pack in CashPacks.LIST do
		if pack.id == id then
			return pack
		end
	end
	return nil
end

-- Pacote com mais dinheiro por Robux; nil se houver empate (nada a destacar).
function CashPacks.bestValue(priceOf: (Pack) -> number): Pack?
	local best: Pack?, rate, tie = nil, 0, false
	for _, pack in CashPacks.LIST do
		local price = priceOf(pack)
		local r = if price > 0 then pack.amount / price else 0
		if r > rate then
			best, rate, tie = pack, r, false
		elseif r == rate then
			tie = true
		end
	end
	return if tie then nil else best
end

return CashPacks
