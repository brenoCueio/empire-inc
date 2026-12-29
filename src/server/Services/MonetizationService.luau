--!strict
--[[
	MonetizationService: compras com Robux e Game Passes.

	- ProcessReceipt usa o ReceiptProcessor: entrega exatamente uma vez, com
	  livro permanente de compras (um registro por PurchaseId, para sempre).
	- Produtos são registrados por id em PRODUCTS; cada um entrega pelo
	  EconomyService/Ledger, nunca mexendo no saldo direto.
	- Game Passes são sempre conferidos no servidor.

	Nada é vendido ainda: os produtos têm id 0 e Premium.REAL_PURCHASES é false.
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

-- Entrega de cada produto: (perfil, id da compra, Robux gastos) -> entregou?
export type Deliver = (profile: any, purchaseId: string, spent: number?) -> boolean
local PRODUCTS: { [number]: { deliver: Deliver, done: (Player) -> () } } = {}

-- Cadastra a entrega de um Developer Product. `done` avisa depois da
-- confirmação oficial do recibo.
function MonetizationService.registerProduct(
	productId: number,
	deliver: Deliver,
	done: (Player) -> ()
)
	assert(productId ~= 0 and not PRODUCTS[productId], `produto repetido: {productId}`)
	PRODUCTS[productId] = { deliver = deliver, done = done }
end

-- Compra simulada: recibo de mentira pelo mesmo ReceiptProcessor, com livro
-- em memória. Só no Modo de teste, cujo perfil nunca é salvo.
local simulated: { [string]: any } = {}
local simulatedStore = {
	get = function(_self: any, key: string): (boolean, any)
		return true, simulated[key]
	end,
	update = function(_self: any, key: string, transform: (any) -> any): (boolean, any)
		simulated[key] = transform(simulated[key])
		return true, simulated[key]
	end,
}

function MonetizationService.simulate(player: Player, purchaseId: string, deliver: Deliver): boolean
	if DataService.environment == "prod" or not DataService.inSandbox(player) then
		return false
	end
	return ReceiptProcessor.process(
		{ PurchaseId = purchaseId, PlayerId = player.UserId, ProductId = 0 },
		{
			ledgerStore = simulatedStore :: any,
			getProfile = DataService.getProfileByUserId,
			saveProfile = function()
				return true
			end,
			grant = function(profile: any, _productId: number, id: string): boolean
				return deliver(profile, id)
			end,
			now = os.time,
		}
	) == "granted"
end

local passCache: { [Player]: { [number]: boolean } } = {}
local passPurchasedCallbacks: { (Player, number) -> () } = {}

-- Avisa quando o jogador compra um Game Pass durante a partida.
function MonetizationService.onPassPurchased(callback: (Player, number) -> ())
	table.insert(passPurchasedCallbacks, callback)
end
local purchaseLedger: any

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
			grant = function(profile: any, productId: number, purchaseId: string): boolean
				local product = PRODUCTS[productId]
				if not product then
					warn(`[Monetization] produto sem entrega cadastrada: {productId}`)
					return false
				end
				return product.deliver(profile, purchaseId, receipt.CurrencySpent)
			end,
			now = os.time,
		})
		if ok and decision == "granted" then
			local player = Players:GetPlayerByUserId(receipt.PlayerId)
			if player then
				StateService.markDirty(player)
				local product = PRODUCTS[receipt.ProductId]
				if product then
					task.spawn(product.done, player)
				end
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
