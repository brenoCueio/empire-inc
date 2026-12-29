--!strict
--[[
	CashPacks: pacotes de dinheiro (regra oficial do Breno, 2026-12-29).
	Valor fixo e exato, igual para todos: não depende do nível nem do
	faturamento, sem bônus escondido. `robux` é o preço proposto, para ajustar
	aqui; com o produto criado, o mostrado é o oficial do Roblox.
	`productId` 0 = produto ainda não criado: só a compra simulada na TESTE.
	`minSpots` (nenhum usa hoje): vende só a partir dessa vaga. Módulo PURO.
]]

local CashPacks = {}

export type Pack = {
	id: string,
	amount: number,
	robux: number,
	productId: number,
	art: string,
	minSpots: number?,
}

CashPacks.LIST = {
	{ id = "cash_5k", amount = 5000, robux = 99, productId = 0, art = "notes" },
	{ id = "cash_10k", amount = 10000, robux = 190, productId = 0, art = "stack" },
	{ id = "cash_50k", amount = 50000, robux = 290, productId = 0, art = "case" },
	{ id = "cash_100k", amount = 100000, robux = 490, productId = 0, art = "cases" },
	{ id = "cash_500k", amount = 500000, robux = 790, productId = 0, art = "safe" },
	{ id = "cash_1m", amount = 1000000, robux = 1490, productId = 0, art = "gold" },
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
