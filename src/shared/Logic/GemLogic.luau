--!strict
--[[
	GemLogic: ÚNICO lugar que soma diamantes (regra do dono).

	Origens aceitas: compra oficial com Robux, distribuição de administrador,
	código oficial e campanha manual. Login, sequência, vendas, níveis, missões
	e eventos nunca pagam: nem existe origem para eles, e GemSpec barra
	qualquer outro arquivo do servidor que mexa em `personal.diamonds`.

	profile.gems.hist = { { id, s = origem, n, by = quem autorizou, t } },
	do mais antigo ao mais novo. O destinatário é o dono do perfil.
	Módulo PURO.
]]

local GemLogic = {}

export type Entry = { id: string, s: string, n: number, by: string, t: number }

GemLogic.SOURCES = table.freeze({
	purchase = true,
	admin = true,
	code = true,
	campaign = true,
}) :: { [string]: boolean }
GemLogic.MAX_PER_GRANT = 100_000
GemLogic.MAX_BALANCE = 1_000_000_000
GemLogic.HISTORY_MAX = 100

local function amountOk(n: any): boolean
	return type(n) == "number" and n % 1 == 0 and n >= 1 and n <= GemLogic.MAX_PER_GRANT
end

function GemLogic.grant(profile: any, entry: Entry): (boolean, string?)
	if not GemLogic.SOURCES[entry.s] then
		return false, "invalid_source"
	elseif not amountOk(entry.n) then
		return false, "invalid_amount"
	elseif type(entry.by) ~= "string" or #entry.by == 0 or #entry.id == 0 then
		return false, "invalid_id"
	end
	local hist = if profile.gems then profile.gems.hist else {}
	for _, e in hist do
		if e.id == entry.id then
			return false, "duplicate"
		end
	end
	if profile.personal.diamonds + entry.n > GemLogic.MAX_BALANCE then
		return false, "balance_cap"
	end
	profile.gems = profile.gems or { hist = hist }
	profile.personal.diamonds += entry.n
	table.insert(hist, { id = entry.id, s = entry.s, n = entry.n, by = entry.by, t = entry.t })
	while #hist > GemLogic.HISTORY_MAX do
		table.remove(hist, 1)
	end
	return true, nil
end

function GemLogic.isValid(gems: any): boolean
	if type(gems) ~= "table" or type(gems.hist) ~= "table" then
		return false
	end
	for _, e in gems.hist do
		if
			type(e) ~= "table"
			or type(e.id) ~= "string"
			or not GemLogic.SOURCES[e.s]
			or not amountOk(e.n)
			or type(e.by) ~= "string"
			or type(e.t) ~= "number"
		then
			return false
		end
	end
	return true
end

return GemLogic
