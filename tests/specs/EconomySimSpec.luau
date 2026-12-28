--!strict
--[[
	Simulação de economia de longo prazo (fila 30): uma loja inicial jogada
	por 2 horas com reposição do próprio dono (compra avulsa com +15%),
	custo de loja aberta e as regras reais de ShopLogic. Confere que o
	começo é lucrativo mas não generoso demais, que o nível sobe num ritmo
	de meses e não de minutos, e que a divulgação ajuda sem quebrar o
	equilíbrio. Vantagens pagas ficam desligadas (nenhum multiplicador).
]]
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local StockLogic = require("../../src/shared/Logic/StockLogic")

local function rngFrom(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function newShop(): any
	return {
		stock = {},
		deliveries = {},
		lotSeq = 0,
		shelves = {},
		open = true,
		rating = { avg = 0, n = 0 },
		stats = { sales = 0, units = 0, customers = 0, lost = 0 },
		prices = {},
		xp = 0,
		level = 1,
	}
end

local LAYOUT = {
	door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
	till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
	s1 = { i = "shelf", x = 3, z = 3, r = 0, t = 1 },
	s2 = { i = "shelf", x = 5, z = 3, r = 0, t = 1 },
	s3 = { i = "shelf_wide", x = 7, z = 3, r = 0, t = 1 },
	f1 = { i = "fridge", x = 10, z = 3, r = 0, t = 1 },
}
local ASSIGN = { s1 = "pasta", s2 = "rice_bag", s3 = "cookies", f1 = "soda_can" }

-- Joga `seconds` segundos; devolve caixa final, vendas e o estado.
local function play(seconds: number, boost: number, seed: number)
	local shop = newShop()
	local sim = ShopLogic.newSim()
	sim.boost = boost
	local rng = rngFrom(seed)
	local cash = 5000
	local revenue, spent, sales = 0, 0, 0
	local negative = false
	for pid, productId in ASSIGN do
		assert(Products.get(productId), productId)
		shop.shelves[pid] = { p = productId, u = 0 }
	end
	local minute = 0
	for step = 1, seconds * 2 do
		-- Dono repõe a cada 30 s o expositor com menos de 1/4 (uma caixa).
		if step % 60 == 0 then
			for pid, productId in ASSIGN do
				local shelf = shop.shelves[pid]
				local product = Products.get(productId)
				local cap = Store.DISPLAYS[LAYOUT[pid].i].units
				if product and shelf.u < cap / 4 then
					local cost = StockLogic.orderCost(product, 1, Products)
					if cash >= cost then
						cash -= cost
						spent += cost
						shelf.u = math.min(cap, shelf.u + product.unitsPerBox)
					end
				end
			end
		end
		for _, e in ShopLogic.step(sim, shop, LAYOUT, 0.5, rng, Products, Store) do
			if e.kind == "sale" and (e.amount or 0) > 0 then
				cash += e.amount
				revenue += e.amount
				sales += 1
				ShopLogic.addXp(shop, Store.XP_PER_SALE + (e.units or 0) * Store.XP_PER_UNIT, Store)
			end
		end
		for _, s in shop.shelves do
			if s.u < 0 then
				negative = true
			end
		end
		if step % 120 == 0 then
			minute += 1
			local upkeep = ShopLogic.openCostPerMinute(LAYOUT, Store)
			cash -= upkeep
			spent += upkeep
		end
	end
	return {
		cash = cash,
		revenue = revenue,
		spent = spent,
		sales = sales,
		shop = shop,
		negative = negative,
	}
end

return function(t: any)
	t.describe("Economia de longo prazo (simulação, sem vantagens pagas)", function()
		local base = play(7200, 1, 21)
		local perHour = (base.cash - 5000) / 2

		t.it("começo lucrativo, sem ficar rico em minutos", function()
			print(
				`    2 h: vendas {base.sales}, faturamento {base.revenue}, gasto {base.spent}, lucro/h {perHour}, nível {base.shop.level}`
			)
			t.truthy(perHour > 300, `lucro por hora baixo demais: {perHour}`)
			t.truthy(perHour < 25_000, `lucro por hora alto demais: {perHour}`)
			t.falsy(base.negative, "estoque negativo")
		end)

		t.it("nível sobe devagar (progressão de meses)", function()
			t.truthy(base.shop.level >= 2, `nível {base.shop.level}`)
			t.truthy(base.shop.level <= 8, `nível {base.shop.level} em 2 h`)
			-- XP total até o nível máximo, no ritmo desta loja inicial.
			local need = 0
			for n = 1, Store.MAX_LEVEL - 1 do
				need += ShopLogic.xpForLevel(n)
			end
			local xpPerHour = 0
			for n = 1, base.shop.level - 1 do
				xpPerHour += ShopLogic.xpForLevel(n)
			end
			xpPerHour = (xpPerHour + base.shop.xp) / 2
			local hours = need / xpPerHour
			print(`    nível máximo nesse ritmo: {math.floor(hours)} h de loja aberta`)
			t.truthy(hours > 150, `nível máximo em {hours} h`)
		end)

		t.it("carga: 10 lojas cheias de clientes cabem no orçamento de CPU", function()
			local shops, sims = {}, {}
			for i = 1, 10 do
				local shop = newShop()
				for pid, productId in ASSIGN do
					shop.shelves[pid] = { p = productId, u = 1000 }
				end
				shops[i] = shop
				sims[i] = ShopLogic.newSim()
				sims[i].boost = 2
			end
			local rng = rngFrom(5)
			-- Aquece até as lojas encherem, depois mede 60 s de jogo.
			for _ = 1, 120 do
				for i = 1, 10 do
					ShopLogic.step(sims[i], shops[i], LAYOUT, 0.5, rng, Products, Store)
				end
			end
			local started = os.clock()
			local events = 0
			for _ = 1, 120 do
				for i = 1, 10 do
					events += #ShopLogic.step(sims[i], shops[i], LAYOUT, 0.5, rng, Products, Store)
				end
			end
			local perSecond = (os.clock() - started) / 60 * 1000
			local inside = 0
			for i = 1, 10 do
				inside += #sims[i].customers
			end
			print(
				`    10 lojas, {inside} clientes dentro, {events} eventos: {string.format(
					"%.2f",
					perSecond
				)} ms de CPU por segundo de jogo`
			)
			t.truthy(inside >= 30, `só {inside} clientes`)
			-- Orçamento: 5% de um núcleo (50 ms por segundo) para a lógica das lojas.
			t.truthy(perSecond < 50, `{perSecond} ms/s`)
		end)

		t.it(
			"última unidade disputada por vários clientes: uma venda, nunca negativo (A03)",
			function()
				local shop = newShop()
				for pid, productId in ASSIGN do
					shop.shelves[pid] = { p = productId, u = if pid == "s1" then 1 else 0 }
				end
				local sim = ShopLogic.newSim()
				sim.boost = 2
				local rng = rngFrom(9)
				local sold = 0
				for _ = 1, 600 do
					for _, e in ShopLogic.step(sim, shop, LAYOUT, 0.5, rng, Products, Store) do
						if e.kind == "sale" then
							sold += e.units or 0
						end
					end
					t.truthy(shop.shelves.s1.u >= 0, "estoque negativo")
				end
				t.eq(sold, 1)
				t.eq(shop.shelves.s1.u, 0)
			end
		)

		t.it("divulgação aumenta vendas sem dobrar o lucro", function()
			local boosted = play(7200, 1.4, 21)
			print(`    com +40%: vendas {boosted.sales} (antes {base.sales})`)
			t.truthy(boosted.sales >= base.sales * 1.1, "campanha sem efeito")
			t.truthy(boosted.sales <= base.sales * 2, "campanha forte demais")
		end)
	end)
end
