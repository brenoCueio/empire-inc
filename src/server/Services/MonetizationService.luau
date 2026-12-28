--!strict
--[[
	MonetizationService: compras com Robux e Game Passes.

	- ProcessReceipt usa o ReceiptProcessor: entrega exatamente uma vez, com
	  livro permanente de compras (um registro por PurchaseId, para sempre).
	- Produtos são registrados por id em PRODUCTS; cada um entrega pelo
	  EconomyService/Ledger, nunca mexendo no saldo direto.
	- Game Passes são sempre conferidos no servidor.

	A Etapa 0 não vende nada ainda: a tabela de produtos começa vazia.
	Política: ver GDD.md, seção Monetização comercial.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ReceiptProcessor = require(script.Parent.Parent.Core.ReceiptProcessor)
local RobloxDataStore = require(script.Parent.Parent.Adapters.RobloxDataStore)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local DataService = require(script.Parent.DataService)
local StateService = require(script.Parent.StateService)

local MonetizationService = {}

-- [productId] = function(profile, purchaseId): boolean
-- Exemplo (pacote de diamantes, entra numa etapa futura):
-- [123456] = function(profile, purchaseId)
--     return Ledger.apply( -- require(script.Parent.Parent.Core.Ledger)
--         profile, { id = `purchase_{purchaseId}`, to = "personal", ... }, os.time())
-- end
local PRODUCTS: { [number]: (profile: any, purchaseId: string) -> boolean } = {}

local passCache: { [Player]: { [number]: boolean } } = {}
local passPurchasedCallbacks: { (Player, number) -> () } = {}

-- Avisa quando o jogador compra um Game Pass durante a partida.
function MonetizationService.onPassPurchased(callback: (Player, number) -> ())
	table.insert(passPurchasedCallbacks, callback)
end
local purchaseLedger: any

local function grant(profile: any, productId: number, purchaseId: string): boolean
	local handler = PRODUCTS[productId]
	if not handler then
		warn(`[Monetization] produto sem entrega cadastrada: {productId}`)
		return false
	end
	return handler(profile, purchaseId)
end

function MonetizationService.init()
	purchaseLedger =
		RobloxDataStore.new(Environment.storeName(DataService.environment, "PurchaseLedger_v1"))
	Players.PlayerRemoving:Connect(function(player)
		passCache[player] = nil
	end)
end

function MonetizationService.start()
	MarketplaceService.ProcessReceipt = function(receipt)
		-- Modo de teste ativo: o perfil em uso é uma cópia que não é salva.
		-- A compra espera (o Roblox tenta de novo) até o jogador sair dele.
		local buyer = Players:GetPlayerByUserId(receipt.PlayerId)
		if buyer and DataService.inSandbox(buyer) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		local ok, decision = pcall(ReceiptProcessor.process, receipt, {
			ledgerStore = purchaseLedger,
			getProfile = DataService.getProfileByUserId,
			saveProfile = DataService.saveNow,
			grant = grant,
			now = os.time,
		})
		if ok and decision == "granted" then
			local player = Players:GetPlayerByUserId(receipt.PlayerId)
			if player then
				StateService.markDirty(player)
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		if not ok then
			warn(`[Monetization] erro ao processar {receipt.PurchaseId}: {decision}`)
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			passCache[player] = passCache[player] or {}
			passCache[player][passId] = true
			for _, callback in passPurchasedCallbacks do
				task.spawn(callback, player, passId)
			end
		end
	end)
end

function MonetizationService.hasPass(player: Player, passId: number): boolean
	local cache = passCache[player]
	if cache and cache[passId] ~= nil then
		return cache[passId]
	end
	local ok, owns =
		pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
	if not ok then
		return false -- não cacheia falha: tenta de novo na próxima consulta
	end
	passCache[player] = passCache[player] or {}
	passCache[player][passId] = owns
	return owns
end

return MonetizationService
