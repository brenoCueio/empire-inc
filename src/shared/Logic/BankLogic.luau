--!strict
--[[
	BankLogic: banco fictício do jogador, puro e testável.

	Custódia separada do saldo do dono (o dinheiro dos depositantes nunca vira
	saldo pessoal nem paga obra). Contas:
	  vault        numerário no cofre
	  atms[pid]    { cash, paper } em cada caixa eletrônico
	  pending      saques confirmando (reservados, ainda não entregues)
	  obligations  quanto o banco deve aos depositantes
	Invariante: vault + Σ atms.cash + pending == obligations.
	Tarifas são receita do negócio e pagas À PARTE (o servidor credita pelo
	livro-caixa); nunca saem da custódia. Valores inteiros, controle do servidor.
]]

local BankLogic = {}

BankLogic.ATM_CASH_MAX = 20_000
BankLogic.ATM_PAPER_MAX = 200
BankLogic.FEE_DEPOSIT = 5
BankLogic.FEE_WITHDRAW = 3

export type Atm = { cash: number, paper: number }
export type Bank = {
	vault: number,
	atms: { [string]: Atm },
	pending: { [string]: { amount: number, atm: string? } },
	obligations: number,
	seq: number,
}

function BankLogic.new(): Bank
	return { vault = 0, atms = {}, pending = {}, obligations = 0, seq = 0 }
end

local function int(n: any): boolean
	return type(n) == "number" and n == n and n % 1 == 0 and n >= 0 and n < 1e12
end

function BankLogic.isValid(bank: any): boolean
	if
		type(bank) ~= "table"
		or not int(bank.vault)
		or not int(bank.obligations)
		or not int(bank.seq)
	then
		return false
	end
	if type(bank.atms) ~= "table" or type(bank.pending) ~= "table" then
		return false
	end
	for pid, a in bank.atms do
		if type(pid) ~= "string" or type(a) ~= "table" or not int(a.cash) or not int(a.paper) then
			return false
		end
	end
	for id, p in bank.pending do
		if type(id) ~= "string" or type(p) ~= "table" or not int(p.amount) then
			return false
		end
	end
	return BankLogic.balanced(bank)
end

function BankLogic.custody(bank: Bank): number
	local total = bank.vault
	for _, a in bank.atms do
		total += a.cash
	end
	for _, p in bank.pending do
		total += p.amount
	end
	return total
end

function BankLogic.balanced(bank: Bank): boolean
	return BankLogic.custody(bank) == bank.obligations
end

-- Caixas eletrônicos que existem na planta (novos começam vazios; removidos
-- devolvem o numerário ao cofre, sem sumir nem duplicar).
function BankLogic.reconcile(bank: Bank, atmPids: { [string]: boolean })
	for pid, a in bank.atms do
		if not atmPids[pid] then
			bank.vault += a.cash
			bank.atms[pid] = nil
		end
	end
	for pid in atmPids do
		if not bank.atms[pid] then
			bank.atms[pid] = { cash = 0, paper = 0 }
		end
	end
	for _, p in bank.pending do
		if p.atm and not bank.atms[p.atm] then
			-- Terminal sumiu no meio da confirmação: se cancelar, volta ao cofre.
			p.atm = nil
		end
	end
end

-- Depósito no guichê (ou no terminal): custódia e obrigação sobem juntas.
function BankLogic.deposit(bank: Bank, amount: number, atm: string?): (boolean, string?)
	if not int(amount) or amount < 1 then
		return false, "bad_amount"
	end
	if atm then
		local a = bank.atms[atm]
		if not a then
			return false, "no_atm"
		end
		if a.cash + amount > BankLogic.ATM_CASH_MAX then
			return false, "atm_full"
		end
		a.cash += amount
	else
		bank.vault += amount
	end
	bank.obligations += amount
	return true, nil
end

-- Saque em duas fases: begin reserva (o dinheiro sai do terminal ou do
-- cofre), commit entrega, cancel devolve. Cada id fecha uma única vez.
function BankLogic.beginWithdraw(bank: Bank, amount: number, atm: string?): (string?, string?)
	if not int(amount) or amount < 1 then
		return nil, "bad_amount"
	end
	if amount > bank.obligations then
		return nil, "no_funds"
	end
	if atm then
		local a = bank.atms[atm]
		if not a then
			return nil, "no_atm"
		end
		if a.paper < 1 then
			return nil, "no_paper"
		end
		if a.cash < amount then
			return nil, "atm_empty"
		end
		a.cash -= amount
		a.paper -= 1
	else
		if bank.vault < amount then
			return nil, "vault_empty"
		end
		bank.vault -= amount
	end
	bank.seq += 1
	local id = `w{bank.seq}`
	bank.pending[id] = { amount = amount, atm = atm }
	return id, nil
end

function BankLogic.commit(bank: Bank, id: string): boolean
	local p = bank.pending[id]
	if not p then
		return false
	end
	bank.pending[id] = nil
	bank.obligations -= p.amount
	return true
end

function BankLogic.cancel(bank: Bank, id: string): boolean
	local p = bank.pending[id]
	if not p then
		return false
	end
	bank.pending[id] = nil
	local a = p.atm and bank.atms[p.atm]
	if a then
		a.cash += p.amount
	else
		bank.vault += p.amount
	end
	return true
end

-- Tesoureiro/dono leva numerário do cofre ao terminal (e repõe papel).
function BankLogic.refill(bank: Bank, atm: string, amount: number): (number, string?)
	local a = bank.atms[atm]
	if not a then
		return 0, "no_atm"
	end
	local move = math.min(amount, bank.vault, BankLogic.ATM_CASH_MAX - a.cash)
	if move < 0 then
		move = 0
	end
	bank.vault -= move
	a.cash += move
	a.paper = BankLogic.ATM_PAPER_MAX
	return move, nil
end

-- Transporte de valores (carro-forte): terminais com pouco dinheiro ou sem
-- papel, em ordem de pid, com quanto cada um recebe do cofre. Não mexe em
-- nada (o servidor cobra a taxa antes e só então aplica com refill).
BankLogic.CIT_LOW_CASH = 4_000
BankLogic.CIT_LOW_PAPER = 20
function BankLogic.transportPlan(
	bank: Bank,
	off: { [string]: boolean }? -- terminais sem acesso: o carro-forte não chega
): { { atm: string, amount: number } }
	local ids = {}
	for pid in bank.atms do
		if not (off and off[pid]) then
			table.insert(ids, pid)
		end
	end
	table.sort(ids)
	local vault = bank.vault
	local out = {}
	for _, pid in ids do
		local a = bank.atms[pid]
		if a.cash < BankLogic.CIT_LOW_CASH or a.paper < BankLogic.CIT_LOW_PAPER then
			local amount = math.max(0, math.min(vault, BankLogic.ATM_CASH_MAX - a.cash))
			vault -= amount
			if amount > 0 or a.paper < BankLogic.CIT_LOW_PAPER then
				table.insert(out, { atm = pid, amount = amount })
			end
		end
	end
	return out
end

-- Senha do guichê (fila 20, parte 2): quem vai ao guichê tira senha e
-- espera; sentado aguenta o dobro do tempo. Cada guichê chama uma senha por
-- vez e atende em TELLER_SECONDS. A fila vive só na sessão (o dinheiro só
-- muda no atendimento, então perder a fila numa queda não perde dinheiro).
BankLogic.TELLER_SECONDS = 8
BankLogic.QUEUE_PATIENCE = 45
BankLogic.QUEUE_MAX = 12

export type Ticket = {
	n: number, -- número da senha
	deposit: boolean,
	amount: number,
	waited: number,
	seated: boolean,
}
export type Queue = {
	seq: number,
	waiting: { Ticket },
	serving: { [number]: { ticket: Ticket, t: number } }, -- guichê -> atendimento
}

function BankLogic.newQueue(): Queue
	return { seq = 0, waiting = {}, serving = {} }
end

-- Tira senha. Sem lugar na fila, recusa (o cliente vai embora).
function BankLogic.takeTicket(q: Queue, deposit: boolean, amount: number, seats: number): Ticket?
	if #q.waiting >= BankLogic.QUEUE_MAX then
		return nil
	end
	q.seq += 1
	local ticket = {
		n = (q.seq - 1) % 999 + 1,
		deposit = deposit,
		amount = amount,
		waited = 0,
		seated = #q.waiting < seats,
	}
	table.insert(q.waiting, ticket)
	return ticket
end

-- Avança o tempo: devolve quem foi chamado (guichê, senha), quem terminou o
-- atendimento e quem desistiu. Guichês além de `tellers` param de chamar.
-- open: quantos têm acesso agora; os outros só terminam quem já atendem.
function BankLogic.queueStep(
	q: Queue,
	tellers: number,
	dt: number,
	open: number?
): {
	called: { { teller: number, ticket: Ticket } },
	done: { Ticket },
	left: { Ticket },
}
	local called, done, left = {}, {}, {}
	for teller, s in q.serving do
		s.t -= dt
		if s.t <= 0 or teller > tellers then
			q.serving[teller] = nil
			if teller > tellers then
				table.insert(left, s.ticket)
			else
				table.insert(done, s.ticket)
			end
		end
	end
	for i = #q.waiting, 1, -1 do
		local tk = q.waiting[i]
		tk.waited += dt
		local patience = BankLogic.QUEUE_PATIENCE * (if tk.seated then 2 else 1)
		if tk.waited > patience then
			table.remove(q.waiting, i)
			table.insert(left, tk)
		end
	end
	local serving = 0
	for _ in q.serving do
		serving += 1
	end
	for teller = 1, tellers do
		if serving >= (open or tellers) then
			break
		end
		if not q.serving[teller] and #q.waiting > 0 then
			local tk = table.remove(q.waiting, 1) :: Ticket
			q.serving[teller] = { ticket = tk, t = BankLogic.TELLER_SECONDS }
			serving += 1
			table.insert(called, { teller = teller, ticket = tk })
		end
	end
	return { called = called, done = done, left = left }
end

-- Marca como sentados os primeiros `seats` da fila.
function BankLogic.seat(q: Queue, seats: number)
	for i, tk in q.waiting do
		tk.seated = tk.seated or i <= seats
	end
end

-- O que ainda funciona num terminal (para avisar o cliente e a interface).
function BankLogic.atmStatus(bank: Bank, atm: string): { deposit: boolean, withdraw: boolean }
	local a = bank.atms[atm]
	if not a then
		return { deposit = false, withdraw = false }
	end
	return {
		deposit = a.cash < BankLogic.ATM_CASH_MAX,
		withdraw = a.cash > 0 and a.paper > 0,
	}
end

return BankLogic
