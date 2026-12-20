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
		["hud.home"] = "Meu terreno",
		["hud.finance"] = "Finanças",
		["finance.title"] = "Painel financeiro",
		["finance.personal"] = "Patrimônio pessoal",
		["finance.businessCash"] = "Caixa das empresas",
		["finance.revenue"] = "Faturamento",
		["finance.expenses"] = "Despesas",
		["finance.profit"] = "Lucro",
		["finance.empty"] = "Abra sua primeira empresa para ver receitas e despesas aqui.",
		["common.close"] = "Fechar",
		["common.ok"] = "OK",
		["plot.forSale"] = "À VENDA",
		["plot.free"] = "Grátis para o seu primeiro negócio",
		["plot.price"] = "E$ {price}",
		["plot.ownedBy"] = "Terreno de {name}",
		["plot.yours"] = "SEU TERRENO",
		["plot.district"] = "Bairro {district}",
		["district.Centro"] = "Centro",
		["district.Comercial"] = "Comercial",
		["district.Residencial"] = "Residencial",
		["district.Industrial"] = "Industrial",
		["plot.claimAction"] = "Pegar este terreno",
		["plot.claimObject"] = "Terreno {id}",
		["notify.plotClaimed"] = "O terreno {id} agora é seu!",
		["notify.plotTaken"] = "Outro jogador pegou este terreno primeiro.",
		["notify.maxDeeds"] = "Você já tem o máximo de terrenos desta versão.",
		["notify.noFunds"] = "Saldo insuficiente.",
		["notify.tooFar"] = "Chegue mais perto do terreno.",
		["notify.noSlot"] = "A cidade está cheia neste servidor. Tente outro servidor.",
		["tutorial.claimLot.title"] = "Escolha seu terreno",
		["tutorial.claimLot.body"] = "Siga a seta dourada até um terreno À VENDA e toque na placa. O primeiro é grátis!",
		["tutorial.welcome.title"] = "Bem-vindo ao seu império",
		["tutorial.welcome.body"] = "Este terreno é seu e fica salvo. Em breve você vai construir sua primeira loja aqui.",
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
		["hud.home"] = "My lot",
		["hud.finance"] = "Finances",
		["finance.title"] = "Finance panel",
		["finance.personal"] = "Personal net worth",
		["finance.businessCash"] = "Business cash",
		["finance.revenue"] = "Revenue",
		["finance.expenses"] = "Expenses",
		["finance.profit"] = "Profit",
		["finance.empty"] = "Open your first business to see revenue and expenses here.",
		["common.close"] = "Close",
		["common.ok"] = "OK",
		["plot.forSale"] = "FOR SALE",
		["plot.free"] = "Free for your first business",
		["plot.price"] = "E$ {price}",
		["plot.ownedBy"] = "{name}'s lot",
		["plot.yours"] = "YOUR LOT",
		["plot.district"] = "{district} district",
		["district.Centro"] = "Downtown",
		["district.Comercial"] = "Commercial",
		["district.Residencial"] = "Residential",
		["district.Industrial"] = "Industrial",
		["plot.claimAction"] = "Take this lot",
		["plot.claimObject"] = "Lot {id}",
		["notify.plotClaimed"] = "Lot {id} is now yours!",
		["notify.plotTaken"] = "Another player took this lot first.",
		["notify.maxDeeds"] = "You already own the maximum number of lots in this version.",
		["notify.noFunds"] = "Not enough money.",
		["notify.tooFar"] = "Get closer to the lot.",
		["notify.noSlot"] = "The city is full on this server. Try another server.",
		["tutorial.claimLot.title"] = "Pick your lot",
		["tutorial.claimLot.body"] = "Follow the golden arrow to a lot FOR SALE and tap the sign. The first one is free!",
		["tutorial.welcome.title"] = "Welcome to your empire",
		["tutorial.welcome.body"] = "This lot is yours and it is saved. Soon you will build your first shop here.",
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
