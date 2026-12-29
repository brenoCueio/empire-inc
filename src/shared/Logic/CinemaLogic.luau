--!strict
--[[
	CinemaLogic: sessões, cadeiras contíguas, ingressos e limpeza (capítulo 8).

	Uma sala = fileiras de cadeiras (rowId -> nº de cadeiras). Sessões em
	sequência: venda -> exibição -> limpeza -> próxima. Um grupo reserva
	cadeiras lado a lado na mesma fileira (exclusivo); a reserva sem
	pagamento expira. Ingresso pago vale uma entrada (validado na catraca uma
	vez). Cancelar antes do início devolve o valor pago; depois, nada.

	Só regras e números: o serviço cobra, devolve e desenha.
]]

local CinemaLogic = {}

CinemaLogic.TICKET = 18 -- $ por cadeira
CinemaLogic.FILM = 90 -- segundos de exibição (curta original)
CinemaLogic.CLEAN = 20 -- limpeza entre sessões
CinemaLogic.SELL = 60 -- venda aberta antes de começar
CinemaLogic.HOLD_TTL = 30 -- reserva sem pagamento expira

export type Ticket = {
	id: string,
	session: number,
	row: string,
	from: number, -- primeira cadeira (1..)
	n: number,
	status: "held" | "paid" | "used" | "cancelled" | "expired",
	untilT: number, -- validade da reserva sem pagamento
	paid: number, -- valor pago (para reembolso coerente)
}
export type Session = {
	id: number,
	start: number,
	ends: number,
	state: "selling" | "showing" | "cleaning" | "done",
	seats: { [string]: { [number]: string } }, -- fileira -> cadeira -> ingresso
}
export type Cinema = {
	rows: { [string]: number },
	sessions: { Session },
	tickets: { [string]: Ticket },
	seq: number,
	tseq: number,
}

function CinemaLogic.new(rows: { [string]: number }): Cinema
	return { rows = rows, sessions = {}, tickets = {}, seq = 0, tseq = 0 }
end

local function sortedRows(c: Cinema): { string }
	local ids = {}
	for id in c.rows do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

local function sessionOf(c: Cinema, id: number): Session?
	for _, s in c.sessions do
		if s.id == id then
			return s
		end
	end
	return nil
end

-- Sessão à venda (abre uma nova se não houver nenhuma por vir).
-- Sessão em exibição agora (espectadores sentados), se houver.
function CinemaLogic.showing(c: Cinema): Session?
	for _, s in c.sessions do
		if s.state == "showing" then
			return s
		end
	end
	return nil
end

function CinemaLogic.current(c: Cinema, now: number): Session
	for _, s in c.sessions do
		if s.state == "selling" then
			return s
		end
	end
	local last = c.sessions[#c.sessions]
	local start = now + CinemaLogic.SELL
	if last and last.state ~= "done" then
		start = math.max(start, last.ends + CinemaLogic.CLEAN + CinemaLogic.SELL)
	end
	c.seq += 1
	local s: Session = {
		id = c.seq,
		start = start,
		ends = start + CinemaLogic.FILM,
		state = "selling",
		seats = {},
	}
	table.insert(c.sessions, s)
	return s
end

-- Cadeiras livres numa sessão (off: fileiras sem acesso não contam).
function CinemaLogic.free(c: Cinema, s: Session, off: { [string]: boolean }?): number
	local n = 0
	for row, count in c.rows do
		if off and off[row] then
			continue
		end
		local taken = s.seats[row] or {}
		for i = 1, count do
			if taken[i] == nil then
				n += 1
			end
		end
	end
	return n
end

-- Reserva n cadeiras lado a lado (a primeira janela livre, fileira por
-- fileira). Exclusiva: cadeiras ocupadas não entram em outra reserva.
-- off: fileiras sem acesso não vendem; ingresso já vendido continua valendo.
function CinemaLogic.reserve(
	c: Cinema,
	sessionId: number,
	n: number,
	now: number,
	off: { [string]: boolean }?
): Ticket?
	local s = sessionOf(c, sessionId)
	if not s or s.state ~= "selling" or now >= s.start or n < 1 or n % 1 ~= 0 then
		return nil
	end
	for _, row in sortedRows(c) do
		if off and off[row] then
			continue
		end
		local taken = s.seats[row] or {}
		local run = 0
		for i = 1, c.rows[row] do
			run = if taken[i] == nil then run + 1 else 0
			if run == n then
				local from = i - n + 1
				c.tseq += 1
				local t: Ticket = {
					id = `t{c.tseq}`,
					session = s.id,
					row = row,
					from = from,
					n = n,
					status = "held",
					untilT = now + CinemaLogic.HOLD_TTL,
					paid = 0,
				}
				s.seats[row] = taken
				for k = from, i do
					taken[k] = t.id
				end
				c.tickets[t.id] = t
				return t
			end
		end
	end
	return nil
end

local function release(c: Cinema, t: Ticket)
	local s = sessionOf(c, t.session)
	local taken = s and s.seats[t.row]
	if taken then
		for k = t.from, t.from + t.n - 1 do
			if taken[k] == t.id then
				taken[k] = nil
			end
		end
	end
end

-- Paga a reserva (antes de expirar e de a sessão começar). Devolve o valor.
function CinemaLogic.pay(c: Cinema, ticketId: string, now: number): number?
	local t = c.tickets[ticketId]
	local s = t and sessionOf(c, t.session)
	if not t or not s or t.status ~= "held" or now > t.untilT or now >= s.start then
		return nil
	end
	t.status = "paid"
	t.paid = t.n * CinemaLogic.TICKET
	return t.paid
end

-- Cancelamento: antes do início devolve o que foi pago; depois, nada (e a
-- cadeira continua dele até o fim da sessão). Devolve o reembolso.
function CinemaLogic.cancel(c: Cinema, ticketId: string, now: number): number?
	local t = c.tickets[ticketId]
	local s = t and sessionOf(c, t.session)
	if not t or not s or (t.status ~= "held" and t.status ~= "paid") then
		return nil
	end
	if now >= s.start then
		return 0
	end
	local refund = t.paid
	t.status, t.paid = "cancelled", 0
	release(c, t)
	return refund
end

-- Catraca: ingresso pago entra uma vez, a partir de 30 s antes do início.
function CinemaLogic.admit(c: Cinema, ticketId: string, now: number): boolean
	local t = c.tickets[ticketId]
	local s = t and sessionOf(c, t.session)
	if not t or not s or t.status ~= "paid" or now < s.start - 30 or now > s.ends then
		return false
	end
	t.status = "used"
	return true
end

-- Avança o relógio: reservas vencidas liberam cadeiras; sessões mudam de
-- estado. Devolve eventos ({ kind, session }).
function CinemaLogic.tick(c: Cinema, now: number): { { kind: string, session: number } }
	local events = {}
	local ids = {}
	for id in c.tickets do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local t = c.tickets[id]
		if t.status == "held" and now > t.untilT then
			t.status = "expired"
			release(c, t)
			table.insert(events, { kind = "expired", session = t.session })
		end
	end
	for _, s in c.sessions do
		if s.state == "selling" and now >= s.start then
			s.state = "showing"
			-- Quem não pagou até o início perde a reserva.
			for _, id in ids do
				local t = c.tickets[id]
				if t.session == s.id and t.status == "held" then
					t.status = "expired"
					release(c, t)
				end
			end
			table.insert(events, { kind = "start", session = s.id })
		elseif s.state == "showing" and now >= s.ends then
			s.state = "cleaning"
			table.insert(events, { kind = "end", session = s.id })
		elseif s.state == "cleaning" and now >= s.ends + CinemaLogic.CLEAN then
			s.state = "done"
			table.insert(events, { kind = "clean", session = s.id })
		end
	end
	-- Guarda só as últimas sessões e os ingressos delas.
	while #c.sessions > 3 and c.sessions[1].state == "done" do
		local old = table.remove(c.sessions, 1) :: Session
		for id, t in c.tickets do
			if t.session == old.id then
				c.tickets[id] = nil
			end
		end
	end
	return events
end

return CinemaLogic
