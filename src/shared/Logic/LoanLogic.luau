--!strict
--[[
	LoanLogic: empréstimo de emergência do Banco Central (fila 27,
	"falência recuperável"), sem Roblox.

	Quem fica sem saldo para repor estoque ou pagar a equipe pode pegar um
	empréstimo (um por vez). O limite cresce com o que a empresa já ganhou
	de verdade (sem contar empréstimos). A dívida é o valor + JUROS fixos e
	é paga sozinha em parcelas a cada PAY_EVERY segundos, só quando o saldo
	passa de RESERVE (o jogador nunca fica sem dinheiro por causa da parcela).
	Quitar antes é permitido, sem multa.

	Salvo em profile.loan = { owe = $, n = parcelas pagas, s = número do
	empréstimo, inst = parcela, total = $ já emprestado na vida }.
]]

local LoanLogic = {}

LoanLogic.MIN = 2_000
LoanLogic.MAX = 50_000
LoanLogic.SHARE = 0.1 -- 10% do que já ganhou
LoanLogic.INTEREST_BP = 1000 -- 10% fixos
LoanLogic.INSTALLMENTS = 20
LoanLogic.PAY_EVERY = 60
LoanLogic.RESERVE = 500

export type Loan = { owe: number, n: number, s: number, inst: number, total: number }

function LoanLogic.new(): Loan
	return { owe = 0, n = 0, s = 0, inst = 0, total = 0 }
end

function LoanLogic.limit(loan: Loan?, lifetimeEarned: number): number
	local earned = lifetimeEarned - (loan and loan.total or 0)
	local v = math.floor(math.max(0, earned) * LoanLogic.SHARE / 100) * 100
	return math.clamp(v, LoanLogic.MIN, LoanLogic.MAX)
end

function LoanLogic.canTake(loan: Loan?, amount: any, lifetimeEarned: number): (boolean, string?)
	if loan and loan.owe > 0 then
		return false, "active"
	end
	if type(amount) ~= "number" or amount % 100 ~= 0 or amount < LoanLogic.MIN then
		return false, "invalid"
	end
	if amount > LoanLogic.limit(loan, lifetimeEarned) then
		return false, "limit"
	end
	return true, nil
end

-- Registra o empréstimo (chamar só DEPOIS de creditar). Devolve a dívida.
function LoanLogic.commit(loan: Loan, amount: number): number
	local owe = (amount * (10000 + LoanLogic.INTEREST_BP) + 9999) // 10000
	loan.owe = owe
	loan.n = 0
	loan.s += 1
	loan.inst = math.max(50, (owe + LoanLogic.INSTALLMENTS - 1) // LoanLogic.INSTALLMENTS)
	loan.total += amount
	return owe
end

-- Parcela devida agora (0 = nada a pagar ou saldo baixo demais).
function LoanLogic.installment(loan: Loan?, cash: number): number
	if not loan or loan.owe <= 0 then
		return 0
	end
	local due = math.min(loan.inst, loan.owe)
	if cash - due < LoanLogic.RESERVE then
		return 0
	end
	return due
end

function LoanLogic.paid(loan: Loan, amount: number)
	loan.owe = math.max(0, loan.owe - amount)
	loan.n += 1
end

function LoanLogic.isValid(loan: any): boolean
	if type(loan) ~= "table" then
		return false
	end
	for _, k in { "owe", "n", "s", "inst", "total" } do
		if type(loan[k]) ~= "number" or loan[k] ~= loan[k] or loan[k] < 0 or loan[k] % 1 ~= 0 then
			return false
		end
	end
	return true
end

return LoanLogic
