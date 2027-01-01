--!strict
--[[
	ManagerLogic: o "gerente" aponta gargalos em linguagem simples (13.3 do
	prompt mestre), com números que o jogador consegue conferir na loja.
	Ex.: "2 expositores vazios e 8 caixas no depósito: falta repositor".

	Cada achado é { key, params, score }: key é texto em Strings
	(manager.*), params vão para a frase, score ordena (maior = mais urgente).
	Módulo PURO: recebe o estado e devolve a lista, sem mexer em nada.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local ShopLogic = if script ~= nil
	then require(script.Parent.ShopLogic)
	else (require :: any)("./ShopLogic")
local StockLogic = if script ~= nil
	then require(script.Parent.StockLogic)
	else (require :: any)("./StockLogic")

local ManagerLogic = {}

export type Finding = { key: string, params: { [string]: any }, score: number }

-- Limites (pequenos de propósito: o aviso só aparece com problema real).
ManagerLogic.DOCK_PILE = 4 -- caixas paradas na doca sem estoquista
ManagerLogic.QUEUE_LONG = 4 -- clientes na fila com caixa sobrando sem gente
ManagerLogic.MISSED = 3 -- clientes que não acharam o mesmo produto
ManagerLogic.DIRTY = 3 -- mesas/quartos/aparelhos sujos sem faxineiro
ManagerLogic.EXITS = 3 -- saídas sem compra pelo mesmo motivo desde a última olhada
-- Motivos que o dono resolve na loja (falta de produto já tem aviso próprio;
-- quem só olhava não é problema).
ManagerLogic.EXIT_CAUSES =
	{ "noCheckout", "selfLimit", "blocked", "queueFull", "slowQueue", "noCabin" }

function ManagerLogic.analyze(
	shop: any,
	layout: { [string]: any },
	products: any,
	config: any,
	sim: any?,
	lanesStaffed: number?
): { Finding }
	local out: { Finding } = {}
	local staff = shop.staff or {}

	-- Expositores vazios com mercadoria guardada e ninguém para repor.
	local empty, boxes = 0, 0
	local counted: { [string]: boolean } = {}
	for _, d in ShopLogic.displays(layout, config) do
		local shelf = shop.shelves and shop.shelves[d.pid]
		local product = (shelf and shelf.p) or ShopLogic.assigned(shop, d.pid)
		if product and (not shelf or shelf.u <= 0) then
			local stored = shop.stock[product] or 0
			if stored > 0 then
				empty += 1
				if not counted[product] then
					counted[product] = true
					boxes += stored
				end
			end
		end
	end
	if empty > 0 and (staff.restocker or 0) == 0 then
		table.insert(out, {
			key = "manager.needRestocker",
			params = { n = empty, boxes = boxes },
			score = 50 + empty * 5,
		})
	end

	-- Caixas acumulando na doca.
	local docked = 0
	for _, n in shop.dock or {} do
		docked += n
	end
	local capacity = StockLogic.capacity(layout, products)
	local stored = StockLogic.stored(shop)
	if docked > 0 and stored >= capacity then
		table.insert(out, {
			key = "manager.storageFull",
			params = { boxes = docked, capacity = capacity },
			score = 70,
		})
	elseif docked >= ManagerLogic.DOCK_PILE and (staff.stocker or 0) == 0 then
		table.insert(out, {
			key = "manager.needStocker",
			params = { boxes = docked },
			score = 40 + docked,
		})
	end

	-- Fila longa com balcão sobrando.
	local checkouts = 0
	local own = config.SELF_CHECKOUTS or {} -- funcionam sem caixa
	for _, entry in layout do
		if
			type(entry) == "table"
			and config.CHECKOUTS
			and config.CHECKOUTS[entry.i]
			and not own[entry.i]
		then
			checkouts += 1
		end
	end
	local queue = if sim and sim.queue then #sim.queue else 0
	local staffed = lanesStaffed or (staff.cashier or 0)
	if queue >= ManagerLogic.QUEUE_LONG and staffed < checkouts then
		table.insert(out, {
			key = "manager.queue",
			params = { n = queue, free = checkouts - staffed },
			score = 60 + queue * 2,
		})
	end

	-- Produto procurado e inexistente na empresa (nem exposto nem guardado).
	local bestId: string?, bestN = nil, 0
	local demand: { [string]: number } = (sim and sim.demand) or {}
	for id, n in demand do
		local onShelf = false
		for _, s in shop.shelves or {} do
			if type(s) == "table" and s.p == id and s.u > 0 then
				onShelf = true
				break
			end
		end
		if
			not onShelf
			and (shop.stock[id] or 0) == 0
			and n >= ManagerLogic.MISSED
			and (n > bestN or (n == bestN and bestId ~= nil and id < bestId))
		then
			bestId, bestN = id, n
		end
	end
	if bestId then
		table.insert(out, {
			key = "manager.missing",
			params = { name = `@product.{bestId}`, n = bestN },
			score = 30 + bestN,
		})
	end

	-- Sujeira acumulada sem faxineiro.
	local dirty = 0
	for _ in (sim and sim.dirty) or {} do
		dirty += 1
	end
	if dirty >= ManagerLogic.DIRTY and (staff.cleaner or 0) == 0 then
		table.insert(
			out,
			{ key = "manager.needCleaner", params = { n = dirty }, score = 35 + dirty }
		)
	end

	-- Oficina com fila de carros e nenhum mecânico.
	local queued = 0
	for _, o in (shop.workshop and shop.workshop.orders) or {} do
		if type(o) == "table" and o.status == "queued" then
			queued += 1
		end
	end
	if queued >= 2 and (staff.mechanic or 0) == 0 then
		table.insert(
			out,
			{ key = "manager.needMechanic", params = { n = queued }, score = 32 + queued }
		)
	end

	-- Clientes saindo sem comprar por um motivo que se resolve na loja.
	local exits = (sim and sim.exits) or {}
	for _, cause in ManagerLogic.EXIT_CAUSES do
		local n = exits[cause] or 0
		if n >= ManagerLogic.EXITS then
			table.insert(out, {
				key = "manager.exits",
				params = { n = n, reason = `@manager.reason.{cause}` },
				score = 55 + n * 2,
			})
			break
		end
	end

	table.sort(out, function(a: Finding, b: Finding)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.key < b.key
	end)
	return out
end

return ManagerLogic
