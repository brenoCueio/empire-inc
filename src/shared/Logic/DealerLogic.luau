--!strict
--[[
	DealerLogic: concessionária e seminovos fictícios (capítulo 8).

	Cada vaga de exposição (pid) guarda no máximo um veículo. O dono compra o
	veículo para o pátio (custo de aquisição + preparação); compradores
	fictícios comparam dois modelos pelo orçamento e pela necessidade,
	reservam, fazem o teste em rota delimitada e compram ou desistem.

	Regras de prova:
	- Reservar o último veículo impede nova reserva (status único por vaga).
	- Teste cancelado devolve o carro à vaga, registra a condição e libera a
	  chave (reserva some).
	- Reserva esquecida (servidor caiu, comprador sumiu) expira sozinha.
	- Venda acontece uma vez: o carro sai do pátio no mesmo passo em que o
	  valor é calculado.

	Valores em $ inteiros. Nada aqui mexe em saldo: o serviço cobra e paga.
]]

local DealerLogic = {}

export type Model = {
	id: string,
	cost: number, -- aquisição
	prep: number, -- preparação (lavagem, revisão)
	price: number, -- preço de venda anunciado
	seats: number,
	cargo: number, -- 0..3 (porta-malas/caçamba)
}

-- Modelos fictícios (sem marcas reais).
DealerLogic.MODELS = table.freeze({
	{ id = "compact", cost = 18_000, prep = 600, price = 23_500, seats = 4, cargo = 1 },
	{ id = "sedan", cost = 32_000, prep = 900, price = 40_500, seats = 5, cargo = 2 },
	{ id = "suv", cost = 52_000, prep = 1_200, price = 64_000, seats = 7, cargo = 2 },
	{ id = "pickup", cost = 46_000, prep = 1_000, price = 57_500, seats = 5, cargo = 3 },
} :: { Model })

DealerLogic.RESERVE_TTL = 180 -- segundos até uma reserva esquecida expirar
DealerLogic.MAX_WEAR = 3 -- testes cancelados até o carro precisar de nova preparação

export type Car = {
	m: string,
	status: "lot" | "reserved" | "test",
	by: number?, -- comprador (id do NPC) com a chave
	since: number, -- quando a reserva/teste começou
	listed: number, -- quando entrou no pátio (dias de pátio)
	wear: number, -- testes cancelados desde a preparação
}
export type Dealer = {
	lot: { [string]: Car },
	seq: number,
	sold: number,
}

function DealerLogic.new(): Dealer
	return { lot = {}, seq = 0, sold = 0 }
end

function DealerLogic.model(id: string): Model?
	for _, m in DealerLogic.MODELS do
		if m.id == id then
			return m
		end
	end
	return nil
end

-- Custo para pôr o modelo no pátio (aquisição + preparação).
function DealerLogic.stockCost(id: string): number?
	local m = DealerLogic.model(id)
	return m and m.cost + m.prep
end

-- Põe um veículo numa vaga vazia. Devolve o custo a cobrar (o serviço cobra
-- antes de chamar; se a cobrança falhar, não chama).
function DealerLogic.stock(d: Dealer, pid: string, modelId: string, now: number): (boolean, string?)
	if d.lot[pid] then
		return false, "occupied"
	end
	if not DealerLogic.model(modelId) then
		return false, "bad_model"
	end
	d.lot[pid] = { m = modelId, status = "lot", since = now, listed = now, wear = 0 }
	return true, nil
end

-- Reserva exclusiva: só um carro "lot" pode ser reservado, por um comprador.
function DealerLogic.reserve(d: Dealer, pid: string, buyer: number, now: number): boolean
	local car = d.lot[pid]
	if not car or car.status ~= "lot" then
		return false
	end
	car.status, car.by, car.since = "reserved", buyer, now
	return true
end

function DealerLogic.startTest(d: Dealer, pid: string, buyer: number, now: number): boolean
	local car = d.lot[pid]
	if not car or car.status ~= "reserved" or car.by ~= buyer then
		return false
	end
	car.status, car.since = "test", now
	return true
end

-- Desistência: devolve à vaga, registra desgaste e libera a chave.
function DealerLogic.cancel(d: Dealer, pid: string, buyer: number): boolean
	local car = d.lot[pid]
	if not car or car.status == "lot" or car.by ~= buyer then
		return false
	end
	if car.status == "test" then
		car.wear += 1
	end
	car.status, car.by = "lot", nil
	return true
end

-- Venda: só quem tem a chave compra; o carro sai do pátio na mesma hora.
function DealerLogic.sell(d: Dealer, pid: string, buyer: number, now: number): any?
	local car = d.lot[pid]
	if not car or car.status == "lot" or car.by ~= buyer then
		return nil
	end
	local m = DealerLogic.model(car.m)
	if not m then
		return nil
	end
	d.lot[pid] = nil
	d.sold += 1
	d.seq += 1
	-- Carro muito testado perde um pouco no preço (desconto de 2% por teste).
	local discount = math.min(car.wear, DealerLogic.MAX_WEAR) * 0.02
	local price = math.floor(m.price * (1 - discount) + 0.5)
	return {
		model = car.m,
		price = price,
		cost = m.cost + m.prep,
		margin = price - (m.cost + m.prep),
		days = math.max(0, now - car.listed) // 86400,
		seq = d.seq,
	}
end

-- Reservas e testes esquecidos voltam ao pátio. Devolve as vagas liberadas.
function DealerLogic.expire(d: Dealer, now: number): { string }
	local freed = {}
	for pid, car in d.lot do
		if car.status ~= "lot" and now - car.since > DealerLogic.RESERVE_TTL then
			car.status, car.by = "lot", nil
			table.insert(freed, pid)
		end
	end
	table.sort(freed)
	return freed
end

-- Comprador fictício: compara até dois modelos disponíveis que cabem no
-- orçamento e atendem à necessidade (lugares/carga). Devolve a vaga.
-- off: vagas sem acesso (o carro continua lá, mas ninguém o escolhe).
function DealerLogic.choose(
	d: Dealer,
	budget: number,
	needSeats: number,
	needCargo: number,
	off: { [string]: boolean }?
): string?
	local options = {}
	for pid, car in d.lot do
		local m = DealerLogic.model(car.m)
		if car.status == "lot" and m and m.price <= budget and not (off and off[pid]) then
			table.insert(options, { pid = pid, m = m })
		end
	end
	-- Ordem estável: o mais barato primeiro, depois a vaga.
	table.sort(options, function(a, b)
		if a.m.price ~= b.m.price then
			return a.m.price < b.m.price
		end
		return a.pid < b.pid
	end)
	local best: string? = nil
	local bestScore = -math.huge
	for i = 1, math.min(2, #options) do
		local o = options[i]
		local score = (if o.m.seats >= needSeats then 2 else 0)
			+ (if o.m.cargo >= needCargo then 2 else 0)
			- o.m.price / budget
		if score > bestScore then
			best, bestScore = o.pid, score
		end
	end
	-- Se nenhum dos dois baratos serve, olha os outros que servem.
	if best and bestScore < 3 then
		for i = 3, #options do
			local o = options[i]
			if o.m.seats >= needSeats and o.m.cargo >= needCargo then
				return o.pid
			end
		end
	end
	return best
end

function DealerLogic.isValid(d: any): boolean
	if type(d) ~= "table" or type(d.lot) ~= "table" then
		return false
	end
	if type(d.seq) ~= "number" or type(d.sold) ~= "number" or d.seq < 0 or d.sold < 0 then
		return false
	end
	for pid, car in d.lot do
		if type(pid) ~= "string" or type(car) ~= "table" or not DealerLogic.model(car.m) then
			return false
		end
		if car.status ~= "lot" and car.status ~= "reserved" and car.status ~= "test" then
			return false
		end
		if car.status ~= "lot" and type(car.by) ~= "number" then
			return false
		end
		if
			type(car.since) ~= "number"
			or type(car.listed) ~= "number"
			or type(car.wear) ~= "number"
		then
			return false
		end
	end
	return true
end

return DealerLogic
