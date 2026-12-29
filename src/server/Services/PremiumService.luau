--!strict
--[[
	PremiumService: loja premium no servidor (DIRETRIZ_2026-12-29_INFRA §15).

	O cliente manda só o id da oferta. O servidor confere ambiente, regra de
	venda e posse. Compra de verdade abre o pedido oficial do Roblox e só
	entrega pelo ProcessReceipt; está desligada em Premium.REAL_PURCHASES.
	No Modo de teste, um recibo simulado passa pelo mesmo ReceiptProcessor.
]]

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ledger = require(script.Parent.Parent.Core.Ledger)
local Premium = require(ReplicatedStorage.Shared.Config.Premium)
local PremiumLogic = require(ReplicatedStorage.Shared.Logic.PremiumLogic)
local DataService = require(script.Parent.DataService)
local EstateService = require(script.Parent.EstateService)
local MonetizationService = require(script.Parent.MonetizationService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)
local StatsService = require(script.Parent.StatsService)

local PremiumService = {}

local HISTORY_SHOWN = 10

function PremiumService.mode(player: Player): PremiumLogic.Mode
	return PremiumLogic.mode(
		DataService.environment,
		DataService.inSandbox(player),
		Premium.REAL_PURCHASES
	)
end

-- Entrega de um pacote de dinheiro. Exatamente o valor anunciado; o id da
-- compra é o id no livro-caixa, então repetir não paga de novo.
local function grantCash(offer: Premium.Offer, simulated: boolean)
	return function(profile: any, purchaseId: string, spent: number?): boolean
		local ok, err = Ledger.apply(profile, {
			id = `purchase_{purchaseId}`,
			to = "personal",
			amount = offer.amount :: number,
			reason = "purchase.cash",
			category = "purchase",
		}, os.time())
		if not ok and err ~= "duplicate" then
			return false
		end
		PremiumLogic.record(profile, {
			id = purchaseId,
			o = offer.id,
			a = offer.amount :: number,
			r = spent or offer.robux,
			t = os.time(),
			s = simulated,
		})
		return true
	end
end

local function granted(player: Player, offer: Premium.Offer, simulated: boolean)
	NetService.get("PremiumGranted"):FireClient(player, offer.id, simulated)
	if not simulated then
		StatsService.add("buys", 1)
		StatsService.add("robux", offer.robux)
	end
	StateService.markDirty(player)
end

function PremiumService.buy(player: Player, id: string): string?
	local offer = Premium.get(id)
	local profile = DataService.getProfile(player)
	if not offer or not profile then
		return "off"
	end
	local mode = PremiumService.mode(player)
	local blocked = PremiumLogic.blocked(offer, profile, mode, Ledger.MAX_BALANCE)
	if blocked then
		return blocked
	end
	if mode == "live" then
		if offer.kind == "pass" then
			MarketplaceService:PromptGamePassPurchase(player, offer.robloxId)
		else
			MarketplaceService:PromptProductPurchase(player, offer.robloxId)
		end
		return nil
	end
	local purchaseId = "sim_" .. HttpService:GenerateGUID(false)
	if offer.pass then
		if not EstateService.simulatePass(player, offer.pass) then
			return "off"
		end
		PremiumLogic.record(profile, {
			id = purchaseId,
			o = offer.id,
			a = 0,
			r = offer.robux,
			t = os.time(),
			s = true,
		})
	elseif
		not offer.amount
		or not MonetizationService.simulate(player, purchaseId, grantCash(offer, true))
	then
		return "off"
	end
	granted(player, offer, true)
	return nil
end

function PremiumService.start()
	for _, offer in Premium.OFFERS do
		if offer.kind == "cash" and offer.robloxId ~= 0 then
			local deliver = grantCash(offer, false)
			MonetizationService.registerProduct(offer.robloxId, deliver, function(player)
				granted(player, offer, false)
			end)
		end
	end
	MonetizationService.onPassPurchased(function(player, passId)
		for _, offer in Premium.OFFERS do
			if offer.kind == "pass" and offer.robloxId == passId then
				granted(player, offer, false)
			end
		end
	end)
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local hist = {}
		local all = profile.store and profile.store.hist or {}
		for i = #all, math.max(1, #all - HISTORY_SHOWN + 1), -1 do
			table.insert(hist, all[i])
		end
		state.premium = {
			mode = PremiumService.mode(player),
			spots = PremiumLogic.spots(profile.estate),
			hist = hist,
		}
	end)
	SecurityService.listen("PremiumBuy", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(id: any, ...)
			return select("#", ...) == 0 and type(id) == "string" and #id <= 32
		end,
	}, function(player: Player, id: string)
		local err = PremiumService.buy(player, id)
		if err then
			NetService.get("Notify"):FireClient(player, `notify.premium.{err}`)
		end
	end)
end

return PremiumService
