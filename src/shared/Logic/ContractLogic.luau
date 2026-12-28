--!strict
--[[
	ContractLogic: contratos de fornecimento recorrente (fila 23, logística).

	O dono contrata N caixas de um produto a cada X minutos. A cada ciclo o
	servidor faz um pedido normal (mesma entrega pela doca), com acréscimo
	menor que o do pedido avulso. Sem saldo ou sem espaço, o ciclo é pulado
	(nada é cobrado) e conta uma falha; depois de MAX_FAILS falhas seguidas o
	contrato é suspenso. Ciclos perdidos (jogador fora) não se acumulam: o
	próximo é agendado a partir de agora, um pedido por vez.

	Salvo em shop.contracts (produto -> contrato).
]]

local ContractLogic = {}

ContractLogic.MARKUP_BP = 500 -- 5% (avulso: 15%)
ContractLogic.EVERY = table.freeze({ 600, 1800, 3600 }) -- segundos permitidos
ContractLogic.MAX = 10
ContractLogic.MAX_FAILS = 3

export type Contract = { b: number, every: number, next: number, fails: number }

function ContractLogic.set(
	shop: any,
	productId: string,
	boxes: number,
	every: number,
	now: number,
	products: any
): (boolean, string?)
	local p = products.get(productId)
	if not p or p.recipe ~= nil or p.kit ~= nil then
		return false, "unknown_product"
	end
	if boxes < 1 or boxes > products.MAX_ORDER_BOXES or boxes % 1 ~= 0 then
		return false, "invalid_boxes"
	end
	if not table.find(ContractLogic.EVERY, every) then
		return false, "invalid_every"
	end
	shop.contracts = shop.contracts or {}
	local count = 0
	for id in shop.contracts do
		if id ~= productId then
			count += 1
		end
	end
	if count >= ContractLogic.MAX then
		return false, "too_many"
	end
	-- O primeiro pedido sai já no próximo passo.
	shop.contracts[productId] = { b = boxes, every = every, next = now, fails = 0 }
	return true, nil
end

function ContractLogic.cancel(shop: any, productId: string): boolean
	if shop.contracts and shop.contracts[productId] then
		shop.contracts[productId] = nil
		return true
	end
	return false
end

-- Contratos com ciclo vencido (ordem fixa por produto).
function ContractLogic.due(shop: any, now: number): { string }
	local out = {}
	for id, c in shop.contracts or {} do
		if now >= c.next then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- Fecha o ciclo: agenda o próximo a partir de agora. Devolve "paused"
-- quando o contrato foi suspenso por falhas seguidas.
function ContractLogic.advance(shop: any, productId: string, ok: boolean, now: number): string?
	local c = shop.contracts and shop.contracts[productId]
	if not c then
		return nil
	end
	c.next = now + c.every
	if ok then
		c.fails = 0
		return nil
	end
	c.fails += 1
	if c.fails >= ContractLogic.MAX_FAILS then
		shop.contracts[productId] = nil
		return "paused"
	end
	return nil
end

function ContractLogic.isValid(contracts: any): boolean
	if type(contracts) ~= "table" then
		return false
	end
	for id, c in contracts do
		if type(id) ~= "string" or type(c) ~= "table" then
			return false
		end
		for _, k in { "b", "every", "next", "fails" } do
			if type(c[k]) ~= "number" or c[k] ~= c[k] or c[k] < 0 then
				return false
			end
		end
	end
	return true
end

return ContractLogic
