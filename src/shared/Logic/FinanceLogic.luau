--!strict
--[[
	FinanceLogic: histórico para o gráfico de Finanças (fila 27), sem Roblox.

	Cada movimentação aceita do saldo pessoal (único saldo do jogador) soma
	numa faixa de BUCKET segundos: r = entradas, e = saídas. Guarda as
	últimas KEEP faixas (4 h de jogo com faixas de 10 min).

	Salvo em profile.finance = { b = { { t = início, r = $, e = $ } } }.
]]

local FinanceLogic = {}

FinanceLogic.BUCKET = 600
FinanceLogic.KEEP = 24

export type Bucket = { t: number, r: number, e: number }

function FinanceLogic.record(finance: any, now: number, income: number, expense: number)
	local list = finance.b
	local start = now - now % FinanceLogic.BUCKET
	local last = list[#list]
	if not last or last.t < start then
		last = { t = start, r = 0, e = 0 }
		table.insert(list, last)
		while #list > FinanceLogic.KEEP do
			table.remove(list, 1)
		end
	end
	last.r += income
	last.e += expense
end

-- Faixas para o gráfico, da mais antiga à atual, preenchendo as vazias.
function FinanceLogic.series(finance: any, now: number): { Bucket }
	local out: { Bucket } = {}
	local byStart: { [number]: Bucket } = {}
	for _, b in (finance and finance.b) or {} do
		byStart[b.t] = b
	end
	local current = now - now % FinanceLogic.BUCKET
	for k = FinanceLogic.KEEP - 1, 0, -1 do
		local t = current - k * FinanceLogic.BUCKET
		local b = byStart[t]
		table.insert(out, { t = t, r = b and b.r or 0, e = b and b.e or 0 })
	end
	return out
end

function FinanceLogic.isValid(finance: any): boolean
	if type(finance) ~= "table" or type(finance.b) ~= "table" or #finance.b > FinanceLogic.KEEP then
		return false
	end
	for _, b in finance.b do
		if type(b) ~= "table" then
			return false
		end
		for _, k in { "t", "r", "e" } do
			if type(b[k]) ~= "number" or b[k] ~= b[k] or b[k] < 0 then
				return false
			end
		end
	end
	return true
end

return FinanceLogic
