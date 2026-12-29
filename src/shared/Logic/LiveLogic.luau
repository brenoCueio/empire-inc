--!strict
--[[
	LiveLogic: o que os administradores programam com o jogo no ar.
	Um documento só, igual para todos os servidores:

	  calendar["AAAA-MM-DD"] = recompensa        (troca o padrão do dia)
	  events[chave]          = { id, from, to }  (janela extra de um evento)
	  off[chave da janela]   = true              (evento desligado)
	  codes[CODIGO]          = { r = { recompensas }, from, to, max, per, on, by, t }
	  campaigns[id]          = { m = mensagem pronta, r = { recompensas }, from, to, on, by, t }

	Datas são texto "AAAA-MM-DD" (comparam em ordem). Módulo PURO.
]]

local LiveLogic = {}

local SECTIONS = { "calendar", "events", "off", "codes", "campaigns" }

LiveLogic.CODE_MIN = 4
LiveLogic.CODE_MAX = 20
LiveLogic.CODES_KEPT = 60 -- códigos lembrados por perfil

function LiveLogic.normalize(doc: any): any
	local out = if type(doc) == "table" then doc else {}
	for _, name in SECTIONS do
		if type(out[name]) ~= "table" then
			out[name] = {}
		end
	end
	return out
end

-- Texto digitado -> código, ou nil se nem parece um.
function LiveLogic.codeKey(text: any): string?
	if type(text) ~= "string" then
		return nil
	end
	local key = string.upper((string.gsub(text, "%s", "")))
	if #key < LiveLogic.CODE_MIN or #key > LiveLogic.CODE_MAX then
		return nil
	end
	return if string.match(key, "^[A-Z0-9]+$") then key else nil
end

-- Por que o jogador não pode usar o código (nil = pode; o total geral é
-- conferido à parte, no contador do DataStore).
function LiveLogic.codeError(code: any?, used: number, date: string): string?
	if not code or not code.on or date < code.from then
		return "invalid"
	elseif date > code.to then
		return "expired"
	elseif used >= code.per then
		return "used"
	end
	return nil
end

function LiveLogic.campaignOpen(campaign: any?, date: string): boolean
	return campaign ~= nil and campaign.on == true and date >= campaign.from and date <= campaign.to
end

-- Contagem de usos no perfil: { [CODIGO, "@campanha" ou "#envio"] = { n, t } }.
function LiveLogic.usedCount(state: any, key: string): number
	local u = state.used and state.used[key]
	return if u then u.n else 0
end

function LiveLogic.use(state: any, key: string, now: number)
	state.used = state.used or {}
	local u = state.used[key] or { n = 0, t = now }
	u.n += 1
	u.t = now
	state.used[key] = u
end

-- Tira do perfil os usos de códigos que nem existem mais. Só roda com o
-- documento carregado, para uma falha de leitura nunca liberar repetição.
function LiveLogic.forget(state: any, doc: any)
	local n = 0
	for _ in state.used or {} do
		n += 1
	end
	if n <= LiveLogic.CODES_KEPT then
		return
	end
	for key in table.clone(state.used) do
		local id = string.match(key, "^@(.+)$")
		-- "#" = envio que ainda pode estar no correio (MailService).
		local alive = string.sub(key, 1, 1) == "#"
			or (if id then doc.campaigns[id] else doc.codes[key]) ~= nil
		if not alive then
			state.used[key] = nil
		end
	end
end

function LiveLogic.isValidUsed(used: any): boolean
	if type(used) ~= "table" then
		return false
	end
	for key, u in used do
		if type(key) ~= "string" or type(u) ~= "table" then
			return false
		end
		if type(u.n) ~= "number" or type(u.t) ~= "number" then
			return false
		end
	end
	return true
end

return LiveLogic
