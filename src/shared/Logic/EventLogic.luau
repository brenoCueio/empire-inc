--!strict
--[[
	EventLogic: qual evento vale num dia e o progresso do jogador nele.
	Dias são números do CalendarLogic. Módulo PURO.

	profile.rewards.ev = { k = janela, base = contadores no começo, got = { gift, m1... } }
]]

local CalendarLogic = if script ~= nil
	then require(script.Parent.CalendarLogic)
	else (require :: any)("./CalendarLogic")

local EventLogic = {}

export type Window = { event: any, start: number, finish: number, key: string }

-- "AAAA-MM-DD" -> dia, ou nil se a data não existe.
function EventLogic.parseDate(text: any): number?
	if type(text) ~= "string" then
		return nil
	end
	local y, m, d = string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
	local year, month, day = tonumber(y), tonumber(m), tonumber(d)
	if not year or not month or not day or month < 1 or month > 12 or day < 1 then
		return nil
	end
	if day > CalendarLogic.daysInMonth(year, month) then
		return nil
	end
	return CalendarLogic.fromDate(year, month, day)
end

function EventLogic.keyOf(id: string, start: number): string
	return `{id}_{CalendarLogic.key(CalendarLogic.toDate(start))}`
end

-- Janelas que terminam hoje ou depois: as programadas no painel primeiro,
-- depois as anuais. Uma janela desligada no painel some.
function EventLogic.windows(config: any, live: any?, today: number): { Window }
	local out: { Window } = {}
	local off = live and live.off or {}
	local function add(event: any, start: number, finish: number)
		local key = EventLogic.keyOf(event.id, start)
		if finish >= today and not off[key] then
			table.insert(out, { event = event, start = start, finish = finish, key = key })
		end
	end
	local keys = {}
	for key in live and live.events or {} do
		table.insert(keys, key)
	end
	table.sort(keys)
	for _, key in keys do
		local w = (live :: any).events[key]
		local event = config.get(w.id)
		local start, finish = EventLogic.parseDate(w.from), EventLogic.parseDate(w.to)
		if event and start and finish then
			add(event, start, finish)
		end
	end
	local year = CalendarLogic.toDate(today).y
	for _, event in config.LIST do
		for y = year - 1, year + 1 do
			local start = EventLogic.parseDate(`{y}-{event.from}`) :: number
			local last = if event.to < event.from then y + 1 else y
			add(event, start, EventLogic.parseDate(`{last}-{event.to}`) :: number)
		end
	end
	return out
end

function EventLogic.current(config: any, live: any?, today: number): Window?
	for _, w in EventLogic.windows(config, live, today) do
		if w.start <= today then
			return w
		end
	end
	return nil
end

function EventLogic.upcoming(config: any, live: any?, today: number, n: number): { Window }
	local out = {}
	for _, w in EventLogic.windows(config, live, today) do
		if w.start > today then
			table.insert(out, w)
		end
	end
	table.sort(out, function(a, b)
		return if a.start ~= b.start then a.start < b.start else a.key < b.key
	end)
	for i = #out, n + 1, -1 do
		out[i] = nil
	end
	return out
end

-- Liga o progresso à janela atual. Outra janela começa do zero, contando a
-- partir dos totais da empresa neste momento. true se mudou.
function EventLogic.sync(state: any, window: Window?, stats: any): boolean
	if not window or (state.ev and state.ev.k == window.key) then
		return false
	end
	state.ev = {
		k = window.key,
		base = { units = stats.units, sales = stats.sales, customers = stats.customers },
		got = {},
	}
	return true
end

function EventLogic.progress(ev: any, stats: any, mission: any): number
	local n = (stats[mission.stat] or 0) - (ev.base[mission.stat] or 0)
	return math.clamp(n, 0, mission.target)
end

function EventLogic.mission(event: any, id: string): any?
	for _, m in event.missions do
		if m.id == id then
			return m
		end
	end
	return nil
end

-- `what`: "gift" ou o id da missão. nil = pode resgatar.
function EventLogic.blocked(state: any, window: Window?, stats: any, what: string): string?
	local ev = state.ev
	if not window or not ev or ev.k ~= window.key then
		return "ended"
	end
	if ev.got[what] then
		return "already"
	end
	if what == "gift" then
		return nil
	end
	local m = EventLogic.mission(window.event, what)
	if not m or EventLogic.progress(ev, stats, m) < m.target then
		return "not_ready"
	end
	return nil
end

function EventLogic.ready(state: any, window: Window?, stats: any): number
	if not window then
		return 0
	end
	local n = if EventLogic.blocked(state, window, stats, "gift") then 0 else 1
	for _, m in window.event.missions do
		if not EventLogic.blocked(state, window, stats, m.id) then
			n += 1
		end
	end
	return n
end

function EventLogic.isValid(ev: any): boolean
	if type(ev) ~= "table" or type(ev.k) ~= "string" then
		return false
	end
	if type(ev.base) ~= "table" or type(ev.got) ~= "table" then
		return false
	end
	for _, field in { "units", "sales", "customers" } do
		if type(ev.base[field]) ~= "number" then
			return false
		end
	end
	return true
end

return EventLogic
