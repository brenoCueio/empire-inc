--!strict
--[[
	RewardLogic: regras do calendário mensal e da sequência de 7 dias (P1).

	Salvo em profile.rewards (opcional, criado no primeiro acesso):
	{
	  month = "AAAA-MM", claimed = { ["29"] = true },  -- dias pegos no mês
	  last = nº do dia do último resgate do calendário,
	  streak = { count, best, cycles, visit, claimed },
	  inv = { [itemId] = n },   -- presentes para colocar no Construir
	  pend = { Grant },         -- não coube: entregue assim que couber
	  free = n,                 -- entregas sem taxa
	  boost = { pct, left }?,   -- segundos que restam (empresa aberta)
	  day = { d, cash },        -- dinheiro emitido hoje (teto diário)
	  hist = { Entry },         -- últimos resgates, o mais novo no fim
	  ev = { k, base, got }?,   -- evento atual (EventLogic)
	  used = { [codigo] = { n, t } }?, -- códigos e campanhas (LiveLogic)
	}

	Duplicação: marcar e entregar acontecem na mesma tabela, no mesmo passo,
	então um salvamento grava os dois ou nenhum. `last` e `streak.claimed` só
	andam para a frente: relógio atrasado de outro servidor não reabre um dia.
	Entre servidores, quem protege é a trava de sessão (ProfileSession).
	Módulo PURO.
]]

local CalendarLogic = if script ~= nil
	then require(script.Parent.CalendarLogic)
	else (require :: any)("./CalendarLogic")
local EventLogic = if script ~= nil
	then require(script.Parent.EventLogic)
	else (require :: any)("./EventLogic")
local LiveLogic = if script ~= nil
	then require(script.Parent.LiveLogic)
	else (require :: any)("./LiveLogic")

local RewardLogic = {}

export type Grant = {
	kind: string,
	a: number?, -- dinheiro
	id: string?, -- item ou mercadoria
	n: number?, -- peças, caixas ou entregas
	pct: number?,
	sec: number?,
	big: boolean?,
	exact: boolean?, -- dinheiro de valor exato, fora do teto do dia
	tx: string?, -- id estável da transação (dinheiro e diamantes)
}

function RewardLogic.new(): any
	return {
		month = "",
		claimed = {},
		last = 0,
		streak = { count = 0, best = 0, cycles = 0, visit = 0, claimed = 0 },
		inv = {},
		pend = {},
		free = 0,
		day = { d = 0, cash = 0 },
		hist = {},
	}
end

-- Dinheiro de N minutos de loja no nível dado, arredondado para $10.
function RewardLogic.cashFor(minutes: number, level: number, config: any): number
	local capped = math.clamp(level, 1, config.CASH_LEVEL_CAP)
	local perMinute = config.CASH_PER_MINUTE * (1 + config.CASH_LEVEL_GROWTH * (capped - 1))
	return math.floor(perMinute * minutes / 10 + 0.5) * 10
end

local function pick(config: any, pool: string, seed: number): string
	local list = config.POOLS[pool]
	return list[seed % #list + 1]
end

-- Recompensa configurada -> o que o jogador recebe. `seed` escolhe o item do
-- grupo: mesma data (ou mesmo ciclo), mesmo item para todos.
function RewardLogic.resolve(reward: any, seed: number, level: number, config: any): Grant
	local g: Grant = { kind = reward.kind, big = reward.big }
	if reward.kind == "cash" then
		if reward.amount then
			g.a, g.exact = reward.amount, true
		else
			g.a = RewardLogic.cashFor(reward.minutes, level, config)
		end
	elseif reward.kind == "item" then
		g.id = reward.id or pick(config, reward.pool, seed)
		g.n = reward.n or 1
	elseif reward.kind == "goods" then
		g.id, g.n = reward.id, reward.boxes
	elseif reward.kind == "delivery" or reward.kind == "gems" then
		g.n = reward.n
	elseif reward.kind == "boost" then
		g.pct, g.sec = reward.pct, reward.minutes * 60
	end
	return g
end

-- Recompensa configurada para um dia. `extra` são datas programadas em
-- tempo de execução (painel administrativo), no mesmo formato de EXACT.
function RewardLogic.rewardOn(date: CalendarLogic.Date, config: any, extra: { [string]: any }?): any
	local key = CalendarLogic.key(date)
	return (extra and extra[key])
		or config.EXACT[key]
		or config.YEARLY[string.sub(key, 6)]
		or (
			if date.d == CalendarLogic.daysInMonth(date.y, date.m)
				then config.LAST_DAY
				else config.TEMPLATE[date.d]
		)
end

-- Cada mês começa em outro ponto do grupo, sem repetir o mês anterior.
local function monthSeed(date: CalendarLogic.Date): number
	return (date.y * 12 + date.m) * 5 + date.d // 7
end

function RewardLogic.dailyGrant(day: number, level: number, config: any, extra: any?): Grant
	local date = CalendarLogic.toDate(day)
	return RewardLogic.resolve(
		RewardLogic.rewardOn(date, config, extra),
		monthSeed(date),
		level,
		config
	)
end

-- Conjunto da semana (rodízio pelos ciclos já completados).
function RewardLogic.streakSet(cycles: number, config: any): (any, number)
	local index = cycles % #config.STREAK_SETS + 1
	return config.STREAK_SETS[index], index
end

function RewardLogic.streakGrants(
	position: number,
	cycles: number,
	level: number,
	config: any
): { Grant }
	local set = RewardLogic.streakSet(cycles, config)
	local out = {}
	for _, reward in set[position] do
		table.insert(out, RewardLogic.resolve(reward, cycles * 7 + position, level, config))
	end
	return out
end

-- Registra o acesso de hoje. A sequência anda por dia de acesso (não de
-- resgate): ontem -> soma 1; faltou um dia -> volta ao dia 1. Chamar ao
-- entrar e na virada do dia. Devolve true se algo mudou.
function RewardLogic.visit(state: any, today: number): boolean
	local changed = false
	local date = CalendarLogic.toDate(today)
	local month = CalendarLogic.monthKey(date)
	-- Só anda para a frente (servidor com relógio atrasado não apaga nada).
	if state.month < month then
		state.month = month
		state.claimed = {}
		changed = true
	end
	local s = state.streak
	if today <= s.visit then
		return changed
	end
	if s.count > 0 and today == s.visit + 1 then
		s.count = s.count % 7 + 1
	else
		s.count = 1
		s.run = 0
	end
	-- run: dias seguidos sem limite de 7 (recorde pessoal).
	s.run = (s.run or 0) + 1
	s.best = math.max(s.best, s.run)
	if s.count == 7 then
		s.cycles += 1
	end
	s.visit = today
	return true
end

-- Ciclos completos ANTES do atual (o 7º dia já somou o seu em visit).
function RewardLogic.cycleIndex(state: any): number
	local s = state.streak
	return if s.count == 7 then s.cycles - 1 else s.cycles
end

function RewardLogic.canClaimDaily(state: any, today: number): boolean
	return today > state.last and state.streak.visit == today
end

function RewardLogic.canClaimStreak(state: any, today: number): boolean
	local s = state.streak
	return s.visit == today and s.count > 0 and today > s.claimed
end

-- Quantas recompensas esperam hoje (indicador do botão de presente).
function RewardLogic.ready(state: any?, today: number): number
	if not state then
		return 0
	end
	return (if RewardLogic.canClaimDaily(state, today) then 1 else 0)
		+ (if RewardLogic.canClaimStreak(state, today) then 1 else 0)
end

-- Dinheiro dentro do teto de emissão do dia.
local function capCash(state: any, today: number, level: number, grant: Grant, config: any)
	if state.day.d ~= today then
		state.day = { d = today, cash = 0 }
	end
	local cap = RewardLogic.cashFor(config.DAILY_CASH_CAP_MINUTES, level, config)
	local amount = math.min(grant.a :: number, math.max(0, cap - state.day.cash))
	grant.a = amount
	state.day.cash += amount
end

local function record(state: any, source: string, today: number, now: number, g: Grant, config: any)
	table.insert(state.hist, {
		s = source,
		d = today,
		t = now,
		k = g.kind,
		a = g.a,
		id = g.id,
		n = g.n,
		pct = g.pct,
	})
	while #state.hist > config.HISTORY_MAX do
		table.remove(state.hist, 1)
	end
end

-- Únicas origens que podem trazer diamantes (regra do dono).
RewardLogic.GEM_SOURCES = table.freeze({ code = true, campaign = true, admin = true })

-- Aplica o teto do dia, dá o id de cada lançamento e anota no histórico.
local function finish(
	state: any,
	source: string,
	grants: { Grant },
	tx: string,
	today: number,
	now: number,
	level: number,
	config: any
): { Grant }
	local out = {}
	for index, g in grants do
		if g.kind == "cash" and not g.exact then
			capCash(state, today, level, g, config)
		end
		if g.kind == "cash" or g.kind == "gems" then
			g.tx = `{tx}_{index}`
		end
		local skip = (g.kind == "cash" and (g.a :: number) <= 0)
			or (g.kind == "gems" and not (RewardLogic.GEM_SOURCES :: any)[source])
		if not skip then
			record(state, source, today, now, g, config)
			table.insert(out, g)
		end
	end
	return out
end

export type ClaimError = "already" | "not_ready"

-- Resgata o dia de hoje. Marca primeiro e devolve o que entregar; quem chama
-- entrega (ou guarda em pend) no mesmo passo, sem esperar nada no meio.
function RewardLogic.claim(
	state: any,
	source: "daily" | "streak",
	userId: number,
	today: number,
	now: number,
	level: number,
	config: any,
	extra: any?
): ({ Grant }?, ClaimError?)
	local grants: { Grant }
	if source == "daily" then
		if today <= state.last then
			return nil, "already"
		elseif not RewardLogic.canClaimDaily(state, today) then
			return nil, "not_ready"
		end
		grants = { RewardLogic.dailyGrant(today, level, config, extra) }
		state.last = today
		state.claimed[tostring(CalendarLogic.toDate(today).d)] = true
	else
		local s = state.streak
		if today <= s.claimed then
			return nil, "already"
		elseif not RewardLogic.canClaimStreak(state, today) then
			return nil, "not_ready"
		end
		grants = RewardLogic.streakGrants(s.count, RewardLogic.cycleIndex(state), level, config)
		s.claimed = today
	end
	local dateKey = CalendarLogic.key(CalendarLogic.toDate(today))
	return finish(state, source, grants, `{source}_{userId}_{dateKey}`, today, now, level, config),
		nil
end

-- Entrega que não é calendário nem sequência: evento, código, campanha ou
-- envio de administrador. Quem chama já marcou o resgate no perfil.
function RewardLogic.give(
	state: any,
	source: string,
	rewards: { any },
	tx: string,
	today: number,
	now: number,
	level: number,
	config: any
): { Grant }
	local grants = {}
	for _, reward in rewards do
		table.insert(grants, RewardLogic.resolve(reward, today, level, config))
	end
	return finish(state, source, grants, tx, today, now, level, config)
end

-- ------------------------------------------------------------------ entrega

function RewardLogic.invTotal(state: any): number
	local n = 0
	for _, count in state.inv do
		n += count
	end
	return n
end

function RewardLogic.invCount(state: any?, itemId: string): number
	return if state then state.inv[itemId] or 0 else 0
end

-- Guarda um presente. Não cabe (limite) -> false. `force` devolve ao
-- inventário uma peça que já era do jogador (vendeu/desfez a colocação).
function RewardLogic.invAdd(
	state: any,
	itemId: string,
	n: number,
	config: any,
	force: boolean?
): boolean
	if not force and RewardLogic.invTotal(state) + n > config.INVENTORY_MAX then
		return false
	end
	state.inv[itemId] = (state.inv[itemId] or 0) + n
	return true
end

function RewardLogic.invTake(state: any?, itemId: string): boolean
	local have = RewardLogic.invCount(state, itemId)
	if have < 1 or not state then
		return false
	end
	state.inv[itemId] = if have > 1 then have - 1 else nil
	return true
end

-- Soma tempo de impulso; percentuais não somam (vale o maior), com teto.
function RewardLogic.addBoost(state: any, pct: number, seconds: number, config: any)
	local b = state.boost or { pct = 0, left = 0 }
	state.boost = {
		pct = math.min(config.BOOST_MAX_PCT, math.max(b.pct, pct)),
		left = math.min(config.BOOST_MAX_SECONDS, b.left + seconds),
	}
end

function RewardLogic.boostPct(state: any?): number
	local b = state and state.boost
	return if b and b.left > 0 then b.pct else 0
end

-- Gasta tempo do impulso (só com a empresa aberta). true quando acabou.
function RewardLogic.tickBoost(state: any, dt: number): boolean
	local b = state.boost
	if not b then
		return false
	end
	b.left -= dt
	if b.left <= 0 then
		state.boost = nil
		return true
	end
	return false
end

-- Usa uma entrega grátis, se houver.
function RewardLogic.takeFreeDelivery(state: any?): boolean
	if not state or state.free < 1 then
		return false
	end
	state.free -= 1
	return true
end

-- ------------------------------------------------------------------ painel

export type DayView = { g: Grant, s: "claimed" | "missed" | "today" | "future" | "before" }

-- O mês inteiro para o painel. `since` = dia em que o jogador começou: antes
-- disso não é dia perdido.
function RewardLogic.month(
	state: any,
	today: number,
	since: number,
	level: number,
	config: any,
	extra: any?
): { DayView }
	local date = CalendarLogic.toDate(today)
	local first = CalendarLogic.fromDate(date.y, date.m, 1)
	local sameMonth = state.month == CalendarLogic.monthKey(date)
	local out = {}
	for d = 1, CalendarLogic.daysInMonth(date.y, date.m) do
		local day = first + d - 1
		local s: any
		if sameMonth and state.claimed[tostring(d)] then
			s = "claimed"
		elseif day == today then
			s = "today"
		elseif day > today then
			s = "future"
		elseif day < since then
			s = "before"
		else
			s = "missed"
		end
		table.insert(out, { g = RewardLogic.dailyGrant(day, level, config, extra), s = s })
	end
	return out
end

-- ------------------------------------------------------------------ validação

local function count(v: any): boolean
	return type(v) == "number" and v == v and v >= 0 and v < 1e13 and math.floor(v) == v
end

function RewardLogic.isValid(state: any): boolean
	if type(state) ~= "table" or type(state.month) ~= "string" then
		return false
	end
	for _, field in { "claimed", "streak", "inv", "pend", "day", "hist" } do
		if type(state[field]) ~= "table" then
			return false
		end
	end
	local s = state.streak
	if
		not count(state.last)
		or not count(state.free)
		or not count(s.count)
		or s.count > 7
		or not count(s.best)
		or not count(s.cycles)
		or not count(s.visit)
		or not count(s.claimed)
		or (s.run ~= nil and not count(s.run))
		or not count(state.day.d)
		or not count(state.day.cash)
	then
		return false
	end
	for d, v in state.claimed do
		if type(d) ~= "string" or v ~= true then
			return false
		end
	end
	for id, n in state.inv do
		if type(id) ~= "string" or not count(n) or n < 1 then
			return false
		end
	end
	for _, list in { state.pend, state.hist } do
		for _, e in list do
			if type(e) ~= "table" then
				return false
			end
		end
	end
	if state.ev ~= nil and not EventLogic.isValid(state.ev) then
		return false
	end
	if state.used ~= nil and not LiveLogic.isValidUsed(state.used) then
		return false
	end
	local b = state.boost
	if b ~= nil then
		if type(b) ~= "table" or type(b.pct) ~= "number" or type(b.left) ~= "number" then
			return false
		end
	end
	return true
end

return RewardLogic
