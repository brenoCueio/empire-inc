--!strict
--[[
	ReceiptProcessor: entrega compras com Robux exatamente UMA vez.

	Módulo PURO (testado com Lune). Usado pelo MonetizationService dentro de
	MarketplaceService.ProcessReceipt.

	Duas camadas de proteção, sem depender de uma lista curta de recibos:
	1. Livro permanente de compras (PurchaseLedger, um DataStore próprio):
	   uma chave por PurchaseId, gravada para sempre com status "granted".
	2. Marcador "pending" no perfil: grava a entrega no perfil ANTES de
	   confirmar no livro, para cobrir uma queda entre os dois passos.

	Fluxo:
	  livro diz "granted"?            -> PurchaseGranted (já entregue)
	  jogador sem perfil carregado?   -> NotProcessedYet (Roblox tenta de novo)
	  perfil já tem "pending"?        -> não entrega de novo, só confirma
	  senão                           -> entrega + marca "pending"
	  salva o perfil (precisa dar certo)
	  grava "granted" no livro (precisa dar certo)
	  remove "pending"                -> PurchaseGranted
]]

export type Store = {
	get: (self: Store, key: string) -> (boolean, any),
	update: (self: Store, key: string, transform: (old: any) -> any) -> (boolean, any),
}

export type Receipt = {
	PurchaseId: string,
	PlayerId: number,
	ProductId: number,
}

export type Deps = {
	ledgerStore: Store,
	getProfile: (userId: number) -> any?,
	saveProfile: (userId: number) -> boolean,
	grant: (profile: any, productId: number, purchaseId: string) -> boolean,
	now: () -> number,
}

export type Decision = "granted" | "not_processed"

local ReceiptProcessor = {}

function ReceiptProcessor.key(purchaseId: string): string
	return `purchase_{purchaseId}`
end

function ReceiptProcessor.process(receipt: Receipt, deps: Deps): Decision
	if
		type(receipt) ~= "table"
		or type(receipt.PurchaseId) ~= "string"
		or #receipt.PurchaseId == 0
	then
		return "not_processed"
	end
	local purchaseId = receipt.PurchaseId
	local ledgerKey = ReceiptProcessor.key(purchaseId)

	local readOk, existing = deps.ledgerStore:get(ledgerKey)
	if not readOk then
		return "not_processed"
	end
	if type(existing) == "table" and existing.status == "granted" then
		return "granted"
	end

	local profile = deps.getProfile(receipt.PlayerId)
	if profile == nil then
		return "not_processed"
	end

	local pending = profile.receipts.pending
	if pending[purchaseId] == nil then
		local granted = deps.grant(profile, receipt.ProductId, purchaseId)
		if not granted then
			return "not_processed"
		end
		pending[purchaseId] = deps.now()
	end

	if not deps.saveProfile(receipt.PlayerId) then
		-- A entrega fica em memória com "pending"; o próximo autosave grava e a
		-- próxima tentativa do Roblox não entrega de novo.
		return "not_processed"
	end

	local now = deps.now()
	local writeOk = deps.ledgerStore:update(ledgerKey, function(_old: any): any
		return {
			status = "granted",
			userId = receipt.PlayerId,
			productId = receipt.ProductId,
			at = now,
		}
	end)
	if not writeOk then
		return "not_processed"
	end

	pending[purchaseId] = nil
	return "granted"
end

return ReceiptProcessor
