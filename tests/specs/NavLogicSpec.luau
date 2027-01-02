--!strict
local NavLogic = require("../../src/shared/Logic/NavLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local DemoMall = require("../../src/shared/Config/DemoMall")

local function rngFrom(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

-- Planta do shopping como o servidor monta (pids na ordem das entradas).
local function mallLayout(): { [string]: any }
	local layout = {}
	for n, entry in DemoMall.entries() do
		layout[`p{n}`] =
			{ i = entry.i, x = entry.x, z = entry.z, f = entry.f or 0, r = entry.r or 0, t = 1 }
	end
	return layout
end

return function(t)
	t.describe("NavLogic (navegação dos NPCs, rodada 15:40)", function()
		t.it("vizinhos de número nunca ficam no mesmo ponto da prateleira ou da porta", function()
			for id = 1, 40 do
				t.truthy(NavLogic.lateral(id, 1.2, 3) ~= NavLogic.lateral(id + 1, 1.2, 3))
				t.truthy(math.abs(NavLogic.lateral(id, 1.8, 5)) <= 1.8)
			end
			t.eq(NavLogic.lateral(7, 1.2, 1), 0)
		end)

		t.it("pontos livres em volta começam pelo lado de quem chega", function()
			local spots = NavLogic.around(0, 0, { 2.5, 4.5 }, 10, 0)
			t.eq(#spots, 16)
			t.truthy(math.abs(spots[1].x - 2.5) < 1e-6 and math.abs(spots[1].z) < 1e-6)
			t.truthy(math.abs(spots[9].x - 4.5) < 1e-6)
		end)

		t.it("a espera não acaba enquanto o boneco anda e avança", function()
			t.eq(NavLogic.holdVerdict(true, 1, 60), "wait")
			-- Antes: 20 s e desistia mesmo andando.
			t.eq(NavLogic.holdVerdict(true, 2, 21), "wait")
			t.eq(NavLogic.holdVerdict(true, 10, 30), "release")
			t.eq(NavLogic.holdVerdict(false, 0, 1), "release")
			t.eq(NavLogic.holdVerdict(true, 0, 150), "release")
		end)

		t.it("motivo técnico da desistência no caixa", function()
			t.eq(NavLogic.checkoutCause(false, false), "blockedCheckout")
			t.eq(NavLogic.checkoutCause(nil, true), "stuckCheckout")
			t.eq(NavLogic.checkoutCause(true, false), "farCheckout")
			t.truthy(NavLogic.TECHNICAL.stuckCheckout)
			t.eq(NavLogic.TECHNICAL.queueFull, nil)
		end)

		t.it("fila do caixa: 3 em linha e o resto dos lados, dentro do caixa", function()
			for behind = 1, 12 do
				local row, side = NavLogic.queueSlot(behind, 3, 4.4)
				t.truthy(row >= 1 and row <= 3, `linha {row}`)
				t.truthy(math.abs(side) <= 4.4, `lado {side}`)
			end
			local r1, s1 = NavLogic.queueSlot(2, 3, 4.4)
			t.eq(r1, 2)
			t.eq(s1, 0)
			local _, s4 = NavLogic.queueSlot(4, 3, 4.4)
			t.truthy(s4 ~= 0)
		end)

		t.it("relatório conta entradas, compras e desistências por motivo", function()
			local r = NavLogic.newReport(0)
			r.entered, r.bought = 5, 3
			NavLogic.noteLeft(r, "queueFull")
			NavLogic.noteLeft(r, "blockedCheckout")
			local all, technical = NavLogic.totals(r)
			t.eq(all, 2)
			t.eq(technical, 1)
			t.eq(
				NavLogic.format(r, 125),
				"2 min: entraram=5 compraram=3 desistiram=2 (técnicas=1) | blockedCheckout=1 queueFull=1"
			)
		end)

		-- Teste real de 30 min (DEV, test 5f048b1, 100 clientes): 2.200
		-- entraram, 292 compraram (13%), 1.249 fila cheia, 261 fila lenta.
		-- A simulação reproduz a lotação de teste (crowdCap 100, crowdBoost
		-- 100/12*6) e o tempo que o boneco leva até a prateleira e o balcão.
		-- Dinheiro dos últimos 30 min simulados: faturamento e custo da mercadoria.
		local lastMoney: any = { revenue = 0, goods = 0, byBiz = {} }
		local lastShop: any = nil
		local function mall30(open: any, payHold: number): NavLogic.Report
			local layout = mallLayout()
			local shop: any = {
				stock = {},
				deliveries = {},
				lotSeq = 0,
				shelves = {},
				open = true,
				rating = { avg = 4, n = 10 },
				stats = { sales = 0, units = 0, customers = 0, lost = 0 },
				prices = {},
				xp = 0,
				level = 10,
			}
			for _, p in Products.LIST do
				shop.stock[p.id] = 200
			end
			local sim = ShopLogic.newSim()
			sim.crowdCap, sim.crowdBoost = 100, 100 / Store.MAX_CUSTOMERS * 6
			local rng = rngFrom(4242)
			local report = NavLogic.newReport(0)
			local money: any = { revenue = 0, goods = 0, byBiz = {} }
			lastMoney = money
			lastShop = shop
			local holds: { [number]: number } = {}
			local function hold(id: number, seconds: number)
				for _, c in sim.customers do
					if c.id == id then
						c.hold = true
						holds[id] = seconds
					end
				end
			end
			ShopLogic.restockAll(shop, layout, Products, open)
			local crowdSum = 0
			for second = 1, 30 * 60 do
				crowdSum += #sim.customers
				if second % 30 == 0 then
					ShopLogic.restockAll(shop, layout, Products, open)
				end
				for id, left in holds do
					if left <= 1 then
						holds[id] = nil
						for _, c in sim.customers do
							if c.id == id then
								c.hold = nil
							end
						end
					else
						holds[id] = left - 1
					end
				end
				for _, e in ShopLogic.step(sim, shop, layout, 1, rng, Products, open, 6) do
					if e.kind == "arrive" then
						report.entered += 1
					elseif e.kind == "sale" then
						report.bought += 1
						money.revenue += e.amount or 0
						for pid, value in (e.byProduct or {}) :: any do
							local biz = Products.businessOf(pid)
							money.byBiz[biz] = (money.byBiz[biz] or 0) + value
							local p = Products.get(pid)
							if p and p.refPrice and p.refPrice > 0 then
								money.goods += value * (p.boxCost / p.unitsPerBox) / p.refPrice
							end
						end
					elseif e.kind == "abandon" then
						NavLogic.noteLeft(report, e.cause)
					elseif e.kind == "shop" then
						hold(e.id :: number, 12) -- anda até as prateleiras
					elseif e.kind == "pay" then
						hold(e.id :: number, payHold) -- anda do lugar na fila até o balcão
					end
				end
			end
			lastMoney.crowd = crowdSum / (30 * 60)
			return report
		end

		t.it("shopping 30 min, como era: reproduz o teste real (fila cheia domina)", function()
			-- Sem a porta que fecha com a fila cheia; o primeiro da fila geral
			-- atravessava até o caixa livre (cerca de 18 s andando).
			local before = mall30(setmetatable({ ENTRY_GATE = 100 }, { __index = Store }), 18)
			print(`    antes: {NavLogic.format(before, 1800)}`)
			t.truthy(before.entered > 1500, `entraram {before.entered}`)
			t.truthy(before.bought < before.entered * 0.25, `compraram {before.bought}`)
			t.truthy((before.left.queueFull or 0) > before.bought, "fila cheia não domina")
		end)

		t.it("tela cd96aa0: balcão de ~15 s, fila lenta domina sem medir o ritmo", function()
			-- Na tela o boneco leva ~10 s da fila até o balcão (a simulação antiga
			-- supunha 2 s): 164 "fila lenta" de 233 desistências.
			local slow = mall30(setmetatable({ QUEUE_WAIT_SHARE = false }, { __index = Store }), 10)
			print(`    tela, sem medir: {NavLogic.format(slow, 1800)}`)
			t.truthy((slow.left.slowQueue or 0) > 60, `fila lenta {slow.left.slowQueue}`)
			local fixed = mall30(Store, 10)
			print(
				`    tela, medindo o balcão: {NavLogic.format(fixed, 1800)} | na loja em média {math.floor(
					lastMoney.crowd
				)}`
			)
			local all, technical = NavLogic.totals(fixed)
			t.eq(technical, 0)
			t.truthy(
				(fixed.left.slowQueue or 0) < (slow.left.slowQueue or 0) / 4,
				`fila lenta {fixed.left.slowQueue}`
			)
			t.truthy(
				fixed.bought >= slow.bought * 0.95,
				`compraram {fixed.bought} (antes {slow.bought})`
			)
			t.truthy(fixed.bought > all * 2, `compraram {fixed.bought}, desistiram {all}`)
		end)

		t.it("shopping 30 min, agora: quem não cabe nem entra e a fila por caixa anda", function()
			local after = mall30(Store, 2)
			print(`    agora: {NavLogic.format(after, 1800)}`)
			local all, technical = NavLogic.totals(after)
			t.eq(technical, 0)
			t.truthy(after.bought >= 600, `compraram {after.bought}`)
			t.truthy(
				(after.left.queueFull or 0) < after.bought * 0.1,
				`fila cheia {after.left.queueFull}`
			)
			t.truthy(after.bought > all, `compraram {after.bought}, desistiram {all}`)
			-- Teste de tela: Varejo -$332 em Finanças. Salários (8 funcionários
			-- do buildMall) e custo de funcionamento da planta inteira caem no
			-- Varejo; com a fila andando, as vendas pagam isso e sobra lucro.
			local staff = Store.STAFF
			local payroll = 6 * staff.cashier.salary
				+ 2 * staff.restocker.salary
				+ staff.stocker.salary
				+ staff.cleaner.salary
			local upkeep = ShopLogic.openCostPerMinute(mallLayout(), Store)
			local costs = 30 * (payroll + upkeep)
			local profit = lastMoney.revenue - lastMoney.goods - costs
			print(
				`    dinheiro 30 min: faturamento {math.floor(lastMoney.revenue)} mercadoria {math.floor(
					lastMoney.goods
				)} salários+funcionamento {costs} lucro {math.floor(profit)}`
			)
			t.truthy(profit > 0, `lucro {profit}`)
			-- Auditoria V50 (Finanças por negócio): nenhum negócio do shopping
			-- fica só com custo. Faturamento de 30 min cobre o funcionamento
			-- das peças dele.
			local open = ShopLogic.openCostByBusiness(mallLayout(), Store, lastShop, Products)
			local lines = {}
			for biz, perMin in open do
				local revenue = lastMoney.byBiz[biz] or 0
				table.insert(lines, `{biz} {math.floor(revenue)}/{perMin * 30}`)
				t.truthy(revenue > perMin * 30, `{biz}: faturou {revenue}, custo {perMin * 30}`)
			end
			table.sort(lines)
			print(`    por negócio (faturamento/funcionamento): {table.concat(lines, " ")}`)
		end)
	end)
end
