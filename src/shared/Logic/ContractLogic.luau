--!strict
--[[
	ContractLogic: contratos de fornecimento recorrente (fila 23, logística).

	O dono contrata N caixas de um produto a cada X minutos. A cada ciclo o
	servidor faz um pedido normal (mesma entrega pela doca), com acréscimo
	menor que o do pedido avulso. Sem saldo ou sem espaço, o ciclo é pulado
	(nada é cobrado) e conta uma falha; depois de MAX_FAILS falhas seguidas o
	contrato é suspenso. Ciclos perdidos (jogador fora) não se acumulam: o
	próximo é agendado a partir de agora, um pedido por vez.

	Contrato com PRAZO: o dono se compromete com TERM entregas e paga só
	+TERM_MARKUP_BP. Cancelar antes do fim cobra multa de TERM_FEE_BP sobre o
	preço de tabela das entregas que faltavam (o servidor cobra a multa com
	id único pelo número da assinatura, shop.contractSeq). Ao fim do prazo o
	contrato acaba sozinho. Suspensão por falhas não cobra multa.

	Salvo em shop.contracts (produto -> contrato).
]]

local ContractLogic = {}

ContractLogic.MARKUP_BP = 500 -- 5% (avulso: 15%)
ContractLogic.EVERY = table.freeze({ 600, 1800, 3600 }) -- segundos permitidos
ContractLogic.MAX = 10
ContractLogic.MAX_FAILS = 3
ContractLogic.TERM = 12 -- entregas do contrato com prazo
ContractLogic.TERM_MARKUP_BP = 200 -- 2%
ContractLogic.TERM_FEE_BP = 1000 -- multa: 10% do que faltava

-- t = entregas restantes (só com prazo); s = número da assinatura.
export type Contract = {
	b: number,
	every: number,
	next: number,
	fails: number,
	t: number?,
	s: number?,
}

-- Acréscimo do contrato (prazo paga menos).
function ContractLogic.markup(c: Contract): number
	return if c.t ~= nil then ContractLogic.TERM_MARKUP_BP else ContractLogic.MARKUP_BP
end

-- Multa para cancelar agora (0 sem prazo).
function ContractLogic.fee(c: Contract, product: any): number
	if c.t == nil or c.t <= 0 then
		return 0
	end
	local base = product.boxCost * c.b * c.t
	return (base * ContractLogic.TERM_FEE_BP + 9999) // 10000
end

function ContractLogic.set(
	shop: any,
	productId: string,
	boxes: number,
	every: number,
	now: number,
	products: any,
	term: number?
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
	if term ~= nil and term ~= 0 and term ~= ContractLogic.TERM then
		return false, "invalid_term"
	end
	local old = shop.contracts[productId]
	if old and old.t ~= nil and old.t > 0 then
		-- Contrato com prazo em andamento: cancele (com multa) antes de mudar.
		return false, "locked_term"
	end
	-- O primeiro pedido sai já no próximo passo.
	local c: Contract = { b = boxes, every = every, next = now, fails = 0 }
	if term == ContractLogic.TERM then
		shop.contractSeq = (shop.contractSeq or 0) + 1
		c.t = term
		c.s = shop.contractSeq
	end
	shop.contracts[productId] = c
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
-- quando o contrato foi suspenso por falhas seguidas e "finished" quando a
-- última entrega do prazo saiu.
function ContractLogic.advance(shop: any, productId: string, ok: boolean, now: number): string?
	local c = shop.contracts and shop.contracts[productId]
	if not c then
		return nil
	end
	c.next = now + c.every
	if ok then
		c.fails = 0
		if c.t ~= nil then
			c.t -= 1
			if c.t <= 0 then
				shop.contracts[productId] = nil
				return "finished"
			end
		end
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
		for _, k in { "t", "s" } do
			if c[k] ~= nil and (type(c[k]) ~= "number" or c[k] ~= c[k] or c[k] < 0) then
				return false
			end
		end
	end
	return true
end

return ContractLogic
