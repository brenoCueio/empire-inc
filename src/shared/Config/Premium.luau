--!strict
--[[
	Premium: catálogo da loja premium (DIRETRIZ_2026-12-29_INFRA §12 a §15).

	REAL_PURCHASES fica false até o Breno autorizar: com ele desligado, nenhum
	pedido de Robux é aberto em ambiente nenhum. No Modo de teste a compra é
	simulada e passa pelo mesmo caminho de entrega das compras de verdade.
	`ready` = o benefício já existe no jogo; sem ele a oferta só aparece como
	"Em preparação". `robux` é o preço sugerido; com produto criado, a tela
	mostra o preço oficial do Roblox. Módulo PURO.
]]

local CashPacks = if script ~= nil
	then require(script.Parent.CashPacks)
	else (require :: any)("./CashPacks")
local Passes = if script ~= nil then require(script.Parent.Passes) else (require :: any)("./Passes")

local Premium = {}

Premium.REAL_PURCHASES = false
Premium.HISTORY_MAX = 50

export type Offer = {
	id: string,
	tab: string,
	kind: "cash" | "pass" | "boost" | "sub",
	robux: number,
	robloxId: number, -- 0 = produto ou passe ainda não criado
	ready: boolean,
	art: string,
	amount: number?,
	minSpots: number?,
	pass: string?,
}

Premium.TABS = {
	{ id = "highlights", icon = "⭐" },
	{ id = "cash", icon = "💵" },
	{ id = "diamonds", icon = "💎" },
	{ id = "passes", icon = "🎫" },
	{ id = "expansions", icon = "🌎" },
	{ id = "building", icon = "🔨" },
	{ id = "vehicles", icon = "🚚" },
	{ id = "decor", icon = "🌳" },
	{ id = "bundles", icon = "🎁" },
	{ id = "boosts", icon = "🚀" },
	{ id = "subscription", icon = "👑" },
}
-- Vitrine da primeira aba (além do pacote de melhor custo-benefício).
Premium.HIGHLIGHTS = { "cash_10k", "expansionI", "skyscraper" }

local OFFERS: { Offer } = {}

for _, pack in CashPacks.LIST do
	table.insert(OFFERS, {
		id = pack.id,
		tab = "cash",
		kind = "cash",
		robux = pack.robux,
		robloxId = pack.productId,
		ready = true,
		art = pack.art,
		amount = pack.amount,
		minSpots = pack.minSpots,
	})
end
for _, key in { "expansionI", "expansionII", "skyscraper" } do
	table.insert(OFFERS, {
		id = key,
		tab = "expansions",
		kind = "pass",
		robux = Passes[key].price,
		robloxId = Passes[key].id,
		ready = true,
		art = key,
		pass = key,
	})
end
-- Preparadas: preço e descrição do GDD, sem benefício no jogo ainda.
local function soon(id: string, tab: string, kind: any, robux: number, art: string)
	table.insert(OFFERS, {
		id = id,
		tab = tab,
		kind = kind,
		robux = robux,
		robloxId = 0,
		ready = false,
		art = art,
	})
end
soon("vip", "passes", "pass", 499, "👑")
soon("doubleProfit", "passes", "pass", 799, "💰")
soon("turbo", "passes", "pass", 399, "⚡")
soon("bigStorage", "passes", "pass", 299, "📦")
soon("bigTeam", "passes", "pass", 349, "👷")
soon("nightManager", "passes", "pass", 249, "🌙")
soon("extraLand", "expansions", "pass", 599, "🌎")
soon("builderPro", "building", "pass", 199, "🔨")
soon("luxuryGarage", "vehicles", "pass", 299, "🚚")
soon("empirePrime", "subscription", "sub", 0, "👑")

Premium.OFFERS = OFFERS

function Premium.get(id: any): Offer?
	for _, offer in OFFERS do
		if offer.id == id then
			return offer
		end
	end
	return nil
end

return Premium
