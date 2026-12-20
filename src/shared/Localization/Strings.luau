--!strict
--[[
	Strings: textos do jogo em português (pt-br) e inglês (en).

	Regra: nenhum texto visível fica escrito direto no código da interface;
	sempre use Strings.get(chave, idioma, parâmetros). Um teste automático
	garante que toda chave existe nos dois idiomas.
	Módulo PURO (testado com Lune).
]]

local Strings = {}

Strings.FALLBACK = "en"

Strings.TABLES = table.freeze({
	["pt-br"] = table.freeze({
		["hud.personalCash"] = "Patrimônio",
		["hud.diamonds"] = "Diamantes",
		["hud.environment"] = "Ambiente: {env}",
		["dev.addCash"] = "+E$ 1.000 (teste)",
		["kick.loadFailed"] = "Não foi possível carregar seus dados. Entre de novo em alguns instantes.",
		["kick.locked"] = "Seus dados ainda estão sendo salvos em outro servidor. Entre de novo em 1 minuto.",
		["kick.newerVersion"] = "Este servidor está desatualizado. Entre de novo para ir a um servidor novo.",
		["kick.lostLock"] = "Sua sessão foi aberta em outro servidor. Para proteger seu progresso, esta foi encerrada.",
		["notify.cashAdded"] = "Você recebeu E$ {amount}",
		["notify.rateLimited"] = "Devagar! Muitas ações em pouco tempo.",
	}),
	["en"] = table.freeze({
		["hud.personalCash"] = "Net worth",
		["hud.diamonds"] = "Diamonds",
		["hud.environment"] = "Environment: {env}",
		["dev.addCash"] = "+E$ 1,000 (test)",
		["kick.loadFailed"] = "We couldn't load your data. Please rejoin in a moment.",
		["kick.locked"] = "Your data is still saving on another server. Please rejoin in 1 minute.",
		["kick.newerVersion"] = "This server is out of date. Please rejoin to get a newer server.",
		["kick.lostLock"] = "Your session was opened on another server. This one was closed to protect your progress.",
		["notify.cashAdded"] = "You received E$ {amount}",
		["notify.rateLimited"] = "Slow down! Too many actions at once.",
	}),
})

-- Converte o código de idioma do Roblox (ex.: "pt-br", "en-us") para um suportado.
function Strings.normalizeLocale(localeId: string?): string
	if type(localeId) ~= "string" then
		return Strings.FALLBACK
	end
	local lower = string.lower(localeId)
	if Strings.TABLES[lower] then
		return lower
	end
	local language = string.match(lower, "^(%a+)")
	if language == "pt" then
		return "pt-br"
	end
	return Strings.FALLBACK
end

function Strings.get(key: string, locale: string?, params: { [string]: any }?): string
	local localeTable = Strings.TABLES[Strings.normalizeLocale(locale)]
	local text = localeTable[key] or Strings.TABLES[Strings.FALLBACK][key] or key
	if params then
		text = string.gsub(text, "{(%w+)}", function(name: string): string?
			local value = params[name]
			return if value ~= nil then tostring(value) else nil
		end)
	end
	return text
end

return Strings
