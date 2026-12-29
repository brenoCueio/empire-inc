--!strict
--[[
	AdminLogic: confere cada pedido do painel administrativo (V50, P4) e o
	aplica no documento ao vivo (LiveLogic). O servidor remonta o pedido campo
	por campo: nada do que o cliente manda entra direto. Módulo PURO.

	Diamantes só cabem em código, campanha e envio, nunca no calendário nem em
	evento (regra do dono).
]]

local Catalog = if script ~= nil
	then require(script.Parent.Parent.Config.Catalog)
	else (require :: any)("../Config/Catalog")
local Events = if script ~= nil
	then require(script.Parent.Parent.Config.Events)
	else (require :: any)("../Config/Events")
local Products = if script ~= nil
	then require(script.Parent.Parent.Config.Products)
	else (require :: any)("../Config/Products")
local EventLogic = if script ~= nil
	then require(script.Parent.EventLogic)
	else (require :: any)("./EventLogic")
local GemLogic = if script ~= nil
	then require(script.Parent.GemLogic)
	else (require :: any)("./GemLogic")
local LiveLogic = if script ~= nil
	then require(script.Parent.LiveLogic)
	else (require :: any)("./LiveLogic")

local AdminLogic = {}

AdminLogic.MAX_CASH = 1_000_000 -- por prêmio de código, campanha ou envio
AdminLogic.MAX_REWARDS = 3
AdminLogic.MAX_CODES = 100
AdminLogic.MAX_CAMPAIGNS = 30
AdminLogic.MAX_AHEAD = 400 -- dias
AdminLogic.MAX_EVENT_DAYS = 60
-- Mensagens prontas (texto `campaign.msg.<id>`): nada digitado por alguém
-- aparece para outro jogador.
AdminLogic.MESSAGES = table.freeze({ "thanks", "update", "sorry", "party", "community" })

local function int(v: any, min: number, max: number): boolean
	return type(v) == "number" and v % 1 == 0 and v >= min and v <= max
end

-- Prêmio limpo, ou nil. `calendar` = dinheiro em minutos de loja (com teto
-- diário) e sem diamantes; senão, dinheiro de valor exato.
function AdminLogic.reward(r: any, calendar: boolean): any?
	if type(r) ~= "table" then
		return nil
	end
	if r.kind == "cash" then
		if calendar then
			return if int(r.n, 1, 60) then { kind = "cash", minutes = r.n } else nil
		end
		return if int(r.n, 1, AdminLogic.MAX_CASH) then { kind = "cash", amount = r.n } else nil
	elseif r.kind == "item" then
		local item = type(r.id) == "string" and Catalog.get(r.id)
		return if item
				and item.layer ~= "floor"
				and item.layer ~= "edge"
				and int(r.n, 1, 10)
			then { kind = "item", id = r.id, n = r.n }
			else nil
	elseif r.kind == "goods" then
		return if type(r.id) == "string"
				and Products.get(r.id)
				and int(r.n, 1, 10)
			then { kind = "goods", id = r.id, boxes = r.n }
			else nil
	elseif r.kind == "delivery" then
		return if int(r.n, 1, 5) then { kind = "delivery", n = r.n } else nil
	elseif r.kind == "boost" then
		return if int(r.n, 5, 120) then { kind = "boost", pct = 25, minutes = r.n } else nil
	elseif r.kind == "gems" and not calendar then
		return if int(r.n, 1, GemLogic.MAX_PER_GRANT) then { kind = "gems", n = r.n } else nil
	end
	return nil
end

local function rewards(list: any): { any }?
	if type(list) ~= "table" or #list < 1 or #list > AdminLogic.MAX_REWARDS then
		return nil
	end
	local out = {}
	for _, r in list do
		local clean = AdminLogic.reward(r, false)
		if not clean then
			return nil
		end
		table.insert(out, clean)
	end
	return out
end

-- Período válido: começa hoje ou depois e termina depois de começar.
local function period(p: any, today: number, maxDays: number): (string?, string?)
	local from, to = EventLogic.parseDate(p.from), EventLogic.parseDate(p.to)
	if
		not from
		or not to
		or from < today
		or to < from
		or to - from >= maxDays
		or from > today + AdminLogic.MAX_AHEAD
	then
		return nil, nil
	end
	return p.from, p.to
end

local function size(t: { [any]: any }): number
	local n = 0
	for _ in t do
		n += 1
	end
	return n
end

export type Context = { today: number, now: number, by: string, id: string }
type Change = (doc: any) -> string? -- devolve o erro, se houver

-- Pedidos que mudam o documento. Cada um devolve a mudança a aplicar (que
-- confere de novo o que depende do documento) ou o erro.
local ACTIONS: { [string]: (p: any, c: Context) -> (Change?, string?) } = {
	calendarSet = function(p, c)
		local day = EventLogic.parseDate(p.date)
		-- Só datas futuras: o dia de hoje pode já ter sido resgatado.
		if not day or day <= c.today or day > c.today + AdminLogic.MAX_AHEAD then
			return nil, "date"
		end
		local reward = AdminLogic.reward(p.reward, true)
		if not reward then
			return nil, "reward"
		end
		reward.big = p.big == true or nil
		return function(doc)
			doc.calendar[p.date] = reward
			return nil
		end
	end,
	calendarClear = function(p, c)
		local day = EventLogic.parseDate(p.date)
		if not day or day <= c.today then
			return nil, "date"
		end
		return function(doc)
			doc.calendar[p.date] = nil
			return nil
		end
	end,
	eventAdd = function(p, c)
		if type(p.id) ~= "string" or not Events.get(p.id) then
			return nil, "event"
		end
		local from, to = period(p, c.today, AdminLogic.MAX_EVENT_DAYS)
		if not from or not to then
			return nil, "date"
		end
		return function(doc)
			for _, w in doc.events do
				if from <= w.to and to >= w.from then
					return "overlap"
				end
			end
			local key = `{p.id}_{from}`
			doc.events[key] = { id = p.id, from = from, to = to }
			doc.off[key] = nil
			return nil
		end
	end,
	eventToggle = function(p)
		if type(p.key) ~= "string" or #p.key > 40 or not string.match(p.key, "^%l+_[%d%-]+$") then
			return nil, "event"
		end
		return function(doc)
			doc.off[p.key] = if p.on == true then nil else true
			return nil
		end
	end,
	codeAdd = function(p, c)
		local key = LiveLogic.codeKey(p.code)
		if not key then
			return nil, "code"
		end
		local from, to = period(p, c.today, AdminLogic.MAX_AHEAD)
		if not from then
			return nil, "date"
		end
		local r = rewards(p.rewards)
		if not r then
			return nil, "reward"
		end
		if not int(p.max, 0, 1_000_000) or not int(p.per, 1, 10) then
			return nil, "limit"
		end
		return function(doc)
			-- Nunca reaproveita um código: o contador e os usos ficam com ele.
			if doc.codes[key] then
				return "exists"
			elseif size(doc.codes) >= AdminLogic.MAX_CODES then
				return "limit"
			end
			doc.codes[key] = {
				r = r,
				from = from,
				to = to,
				max = p.max,
				per = p.per,
				on = true,
				by = c.by,
				t = c.now,
			}
			return nil
		end
	end,
	codeToggle = function(p)
		local key = LiveLogic.codeKey(p.code)
		if not key then
			return nil, "code"
		end
		return function(doc)
			if not doc.codes[key] then
				return "code"
			end
			doc.codes[key].on = p.on == true
			return nil
		end
	end,
	campaignAdd = function(p, c)
		if not table.find(AdminLogic.MESSAGES, p.message) then
			return nil, "message"
		end
		local from, to = period(p, c.today, AdminLogic.MAX_EVENT_DAYS)
		if not from then
			return nil, "date"
		end
		local r = rewards(p.rewards)
		if not r then
			return nil, "reward"
		end
		return function(doc)
			if size(doc.campaigns) >= AdminLogic.MAX_CAMPAIGNS then
				return "limit"
			end
			doc.campaigns[c.id] =
				{ m = p.message, r = r, from = from, to = to, on = true, by = c.by, t = c.now }
			return nil
		end
	end,
	campaignToggle = function(p)
		if type(p.id) ~= "string" or #p.id > 40 then
			return nil, "campaign"
		end
		return function(doc)
			if not doc.campaigns[p.id] then
				return "campaign"
			end
			doc.campaigns[p.id].on = p.on == true
			return nil
		end
	end,
}

function AdminLogic.change(action: string, payload: any, c: Context): (Change?, string?)
	local fn = ACTIONS[action]
	if not fn or type(payload) ~= "table" then
		return nil, "action"
	end
	return fn(payload, c)
end

-- Envio direto a um jogador.
export type Send = { userId: number, message: string, rewards: { any } }
function AdminLogic.send(p: any): (Send?, string?)
	if type(p) ~= "table" or not int(p.userId, 1, 2 ^ 53) then
		return nil, "player"
	elseif not table.find(AdminLogic.MESSAGES, p.message) then
		return nil, "message"
	end
	local r = rewards(p.rewards)
	if not r then
		return nil, "reward"
	end
	return { userId = p.userId, message = p.message, rewards = r }, nil
end

-- Resumo do pedido para o registro: curto e sem nada além do que foi pedido.
function AdminLogic.summary(payload: any): string
	local parts = {}
	local function add(value: any, depth: number)
		if type(value) == "table" and depth < 4 then
			local keys = {}
			for k in value do
				table.insert(keys, k)
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			for _, k in keys do
				if type(value[k]) == "table" then
					add(value[k], depth + 1)
				else
					local text = string.sub(tostring(value[k]), 1, 24)
					table.insert(
						parts,
						if type(k) == "string" then `{string.sub(k, 1, 12)}={text}` else text
					)
				end
			end
		end
	end
	add(payload, 0)
	return string.sub(table.concat(parts, " "), 1, 160)
end

-- Tira o que venceu há tempo. O calendário guarda o mês atual inteiro.
function AdminLogic.prune(doc: any, today: number)
	local function old(text: any, days: number): boolean
		local day = EventLogic.parseDate(text)
		return day == nil or day < today - days
	end
	for date in table.clone(doc.calendar) do
		if old(date, 40) then
			doc.calendar[date] = nil
		end
	end
	for _, name in { "events", "codes", "campaigns" } do
		for key, e in table.clone(doc[name]) do
			if old(e.to, if name == "events" then 7 else 90) then
				doc[name][key] = nil
			end
		end
	end
	for key in table.clone(doc.off) do
		if old(string.match(key, "_(.+)$"), 400) then
			doc.off[key] = nil
		end
	end
end

return AdminLogic
