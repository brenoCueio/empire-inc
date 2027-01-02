--!strict
--[[
	Ledger: o livro-caixa. É a ÚNICA forma de mudar dinheiro num perfil.

	Módulo PURO (testado com Lune). O EconomyService do servidor é o único
	que chama este módulo.

	Contas:
	- "personal"          patrimônio pessoal do jogador
	- "business:<id>"     caixa de uma empresa do jogador
	- nil                 fora do jogo (vendas a NPCs, compras do sistema)

	Tipos de transação (category):
	- "revenue"     entra no caixa da empresa e conta como faturamento
	- "expense"     sai do caixa da empresa e conta como despesa
	- "income"      entra no patrimônio pessoal (missões, recompensas)
	- "refund"      devolve um gasto pessoal (peça retirada): não é ganho
	- "spend"       sai do patrimônio pessoal (compra de lote, item)
	- "transfer"    entre duas contas do mesmo jogador (retirada de lucro, aporte)
	- "purchase"    entrega de compra com Robux
	- "admin"       ajuste de teste (só fora da produção)

	Regras: valor inteiro positivo, saldo nunca negativo, nunca acima do teto,
	transferência atômica (tudo ou nada), id de transação nunca repetido.
]]

local Ledger = {}

Ledger.MAX_BALANCE = 1_000_000_000_000
Ledger.MAX_REASON_LENGTH = 64
Ledger.AUDIT_LOG_LIMIT = 50
Ledger.RECENT_TX_LIMIT = 100

export type Category =
	"revenue"
	| "expense"
	| "income"
	| "spend"
	| "refund"
	| "transfer"
	| "purchase"
	| "admin"

export type Transaction = {
	id: string,
	from: string?,
	to: string?,
	amount: number,
	reason: string,
	category: Category,
	-- Empresa à qual a receita/despesa é atribuída nos relatórios (o dinheiro
	-- fica no saldo único "personal").
	business: string?,
}

export type Error =
	"invalid_amount"
	| "invalid_reason"
	| "invalid_id"
	| "invalid_accounts"
	| "unknown_account"
	| "insufficient_funds"
	| "balance_cap"
	| "duplicate"
	| "invalid_category"

local CATEGORIES: { [string]: boolean } = {
	revenue = true,
	expense = true,
	income = true,
	spend = true,
	refund = true,
	transfer = true,
	purchase = true,
	admin = true,
}

local function resolve(profile: any, ref: string): any?
	if ref == "personal" then
		return profile.personal
	end
	local businessId = string.match(ref, "^business:(.+)$")
	if businessId then
		return profile.businesses[businessId]
	end
	return nil
end

local function isPositiveInteger(n: any): boolean
	return type(n) == "number"
		and n == n
		and n >= 1
		and n <= Ledger.MAX_BALANCE
		and math.floor(n) == n
end

-- Compras de mercadoria (estoque), para o lucro sobre o vendido.
Ledger.STOCK_REASONS = table.freeze({
	["supply.order"] = true,
	["supply.pickup"] = true,
	["supply.contract"] = true,
	["fuel.order"] = true,
} :: { [string]: boolean })

function Ledger.balance(profile: any, ref: string): number?
	local account = resolve(profile, ref)
	return account and account.cash
end

-- Lucro calculado de uma empresa (nunca salvo, para não divergir).
function Ledger.profit(profile: any, businessId: string): number?
	local b = profile.businesses[businessId]
	if not b then
		return nil
	end
	return b.revenue - b.expenses
end

function Ledger.apply(profile: any, tx: Transaction, now: number): (boolean, Error?)
	if type(tx) ~= "table" then
		return false, "invalid_accounts"
	end
	if type(tx.id) ~= "string" or #tx.id == 0 or #tx.id > 64 then
		return false, "invalid_id"
	end
	if not isPositiveInteger(tx.amount) then
		return false, "invalid_amount"
	end
	if type(tx.reason) ~= "string" or #tx.reason == 0 or #tx.reason > Ledger.MAX_REASON_LENGTH then
		return false, "invalid_reason"
	end
	if not CATEGORIES[tx.category] then
		return false, "invalid_category"
	end
	if tx.from == nil and tx.to == nil then
		return false, "invalid_accounts"
	end
	if tx.from ~= nil and tx.from == tx.to then
		return false, "invalid_accounts"
	end

	local ledger = profile.ledger
	if table.find(ledger.recentTxIds, tx.id) then
		return false, "duplicate"
	end

	local fromAccount = if tx.from then resolve(profile, tx.from) else nil
	local toAccount = if tx.to then resolve(profile, tx.to) else nil
	if (tx.from and not fromAccount) or (tx.to and not toAccount) then
		return false, "unknown_account"
	end

	-- Verifica tudo ANTES de mudar qualquer valor (atomicidade).
	if fromAccount and fromAccount.cash < tx.amount then
		return false, "insufficient_funds"
	end
	if toAccount and toAccount.cash + tx.amount > Ledger.MAX_BALANCE then
		return false, "balance_cap"
	end

	if fromAccount then
		fromAccount.cash -= tx.amount
	end
	if toAccount then
		toAccount.cash += tx.amount
	end

	-- Estatísticas separadas (requisito 5: faturamento, despesas, patrimônio).
	local report = if type(tx.business) == "string" then profile.businesses[tx.business] else nil
	if tx.category == "revenue" then
		local r = report or (if toAccount ~= profile.personal then toAccount else nil)
		if r then
			r.revenue = math.min(r.revenue + tx.amount, Ledger.MAX_BALANCE)
		end
	elseif tx.category == "expense" then
		local r = report or (if fromAccount ~= profile.personal then fromAccount else nil)
		if r then
			r.expenses = math.min(r.expenses + tx.amount, Ledger.MAX_BALANCE)
			-- Finanças, lucro sobre o vendido: mercadoria comprada fica à parte
			-- (vira custo só quando vende). Campo opcional, só estatística.
			if Ledger.STOCK_REASONS[tx.reason] then
				local any = r :: any
				any.bought = math.min((any.bought or 0) + tx.amount, Ledger.MAX_BALANCE)
			end
		end
	end
	if tx.category == "refund" and tx.to == "personal" and tx.from == nil then
		-- Comprar e retirar em círculo não pode inflar o "ganho" (limite do
		-- empréstimo, missões): abate do que foi gasto.
		profile.personal.lifetimeSpent = math.max(profile.personal.lifetimeSpent - tx.amount, 0)
	elseif tx.to == "personal" and tx.from == nil then
		profile.personal.lifetimeEarned =
			math.min(profile.personal.lifetimeEarned + tx.amount, Ledger.MAX_BALANCE)
	elseif tx.from == "personal" and tx.to == nil then
		profile.personal.lifetimeSpent =
			math.min(profile.personal.lifetimeSpent + tx.amount, Ledger.MAX_BALANCE)
	end

	table.insert(ledger.recentTxIds, tx.id)
	while #ledger.recentTxIds > Ledger.RECENT_TX_LIMIT do
		table.remove(ledger.recentTxIds, 1)
	end
	table.insert(ledger.log, {
		id = tx.id,
		from = tx.from,
		to = tx.to,
		amount = tx.amount,
		reason = tx.reason,
		at = now,
	})
	while #ledger.log > Ledger.AUDIT_LOG_LIMIT do
		table.remove(ledger.log, 1)
	end
	return true, nil
end

return Ledger
