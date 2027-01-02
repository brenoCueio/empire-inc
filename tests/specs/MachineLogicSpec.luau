--!strict
-- Máquinas que vendem sozinhas: dados, estoque, reposição, venda e perfil.
local AccessNeeds = require("../../src/shared/Config/AccessNeeds")
local Catalog = require("../../src/shared/Config/Catalog")
local Machines = require("../../src/shared/Config/Machines")
local Products = require("../../src/shared/Config/Products")
local Sounds = require("../../src/shared/Config/Sounds")
local VendingKits = require("../../src/shared/Config/VendingKits")
local MachineLogic = require("../../src/shared/Logic/MachineLogic")

local function shopOf(stock: { [string]: number }?): any
	return { stock = stock or {}, staff = {} }
end
local function layoutOf(...: string): { [string]: any }
	local out = {}
	for n, id in { ... } do
		out[`p{n}`] = { i = id }
	end
	return out
end
local function setup(itemId: string, stock: { [string]: number }?): (any, { [string]: any })
	local shop, layout = shopOf(stock), layoutOf(itemId)
	MachineLogic.reconcile(shop, layout, Products, Machines)
	return shop, layout
end
local function fixed(v: number): () -> number
	return function()
		return v
	end
end

-- Roda n segundos atendendo na hora quem chega; devolve os eventos.
local function run(shop: any, layout: any, sim: any, n: number, rng: () -> number): { any }
	local all = {}
	for _ = 1, n do
		for _, v in sim.visitors do
			MachineLogic.arrived(sim, v.id, true)
		end
		for _, e in MachineLogic.step(sim, shop, layout, 1, rng, Products, Machines, 100) do
			table.insert(all, e)
		end
	end
	return all
end

return function(t)
	t.describe("Máquinas de venda", function()
		t.it("dados completos: item, modelo, som, acesso, grupo e mercadoria", function()
			for id, spec in Machines.LIST do
				t.truthy(Catalog.get(id), `{id} fora do catálogo`)
				t.truthy(AccessNeeds.ITEMS[id], `{id} sem regra de acesso`)
				t.truthy(Sounds.get(spec.sound), `{id} sem som`)
				local goods = 0
				for _, p in Products.LIST :: any do
					if Machines.accepts(id, p) then
						goods += 1
						t.truthy(p.refPrice * p.unitsPerBox > p.boxCost, `{p.id} dá prejuízo`)
					end
				end
				if spec.play then
					t.eq(goods, 0)
					t.truthy(spec.play.price > 0 and spec.play.seats >= 1)
				end
				t.truthy(goods >= spec.slots, `{id} aceita só {goods} produtos`)
				local groups = 0
				for _, g in Machines.GROUPS do
					groups += if g.kinds[spec.kind] then 1 else 0
				end
				t.eq(groups, 1, `{id} em um grupo`)
				if spec.play then
					continue -- modelo de decoração, sem vitrine
				end
				local names = {}
				for _, piece in (VendingKits.get(id) :: any).pieces do
					names[piece.n] = true
				end
				for k = 1, spec.slots do
					t.truthy(names[`Goods_{k}_1`], `{id} sem vitrine {k}`)
				end
				t.truthy(names.Screen and names.Outlet and names.Level_5, `{id} sem tela ou saída`)
			end
			local known = {}
			for _, p in Products.LIST :: any do
				known[p.family or p.id] = true
			end
			for id, spec in Machines.LIST do
				for g in spec.goods do
					t.truthy(known[g], `{id}: {g} não existe`)
				end
			end
		end)

		t.it("preço dos itens antigos não mudou", function()
			t.eq((Catalog.get("vending_machine") :: any).price, 1200)
			t.eq((Catalog.get("gumball_machine") :: any).price, 150)
			t.eq((Catalog.get("popcorn_cart") :: any).price, 700)
		end)

		t.it("caixa da mão: enche, sobra volta à mão e recusa o que não serve", function()
			local shop, layout = setup("vending_machine")
			shop.hand = { p = "soda_can", u = 24 }
			local ok, _, units = MachineLogic.fillFromHand(shop, layout, "p1", Products, Machines)
			t.truthy(ok)
			t.eq(units, 12)
			t.eq(shop.hand.u, 12)
			shop.hand = { p = "pasta", u = 5 }
			local bad, err = MachineLogic.fillFromHand(shop, layout, "p1", Products, Machines)
			t.falsy(bad)
			t.eq(err, "wrong_product")
			t.eq(shop.hand.u, 5)
			shop.hand = nil
			t.eq(
				select(2, MachineLogic.fillFromHand(shop, layout, "p1", Products, Machines)),
				"no_stock"
			)
		end)

		t.it("vende sem caixa: dinheiro, estoque e histórico no mesmo passo", function()
			local shop, layout = setup("vending_machine")
			local m = shop.machines.list.p1
			m.s[1] = { p = "soda_can", u = 5 }
			local sold, money = 0, 0
			for _, e in run(shop, layout, MachineLogic.newSim(), 600, fixed(0)) do
				if e.kind == "sale" then
					sold += e.u
					money += e.amount
				end
			end
			t.eq(sold, 5)
			t.eq(m.s[1].u, 0)
			t.eq(m.n, 5)
			t.eq(m.r, money)
			t.eq(m.r, 5 * (Products.get("soda_can") :: any).refPrice)
			t.eq(m.h[1].r, money)
			t.eq(MachineLogic.status(m), "empty")
			t.eq(
				#MachineLogic.step(
					MachineLogic.newSim(),
					shop,
					layout,
					600,
					fixed(0),
					Products,
					Machines,
					100
				),
				0,
				"vazia não atrai ninguém"
			)
		end)

		t.it("desligar no meio do atendimento não cobra nem gasta estoque", function()
			local shop, layout = setup("vending_machine")
			local m = shop.machines.list.p1
			m.s[1] = { p = "soda_can", u = 5 }
			local sim = MachineLogic.newSim()
			run(shop, layout, sim, 30, fixed(0))
			t.truthy(next(sim.reserved), "alguém esperando o produto")
			local n, u = m.n, m.s[1].u
			m.off = true
			run(shop, layout, sim, 2, fixed(0))
			t.eq(#sim.visitors, 0)
			t.eq(next(sim.reserved), nil)
			t.eq(m.n, n)
			t.eq(m.s[1].u, u)
		end)

		t.it("repositor: máquina pedida primeiro, espaço mais vazio depois", function()
			local shop, layout =
				shopOf({ soda_can = 2, chips = 1 }), layoutOf("vending_machine", "vending_machine")
			MachineLogic.reconcile(shop, layout, Products, Machines)
			local list = shop.machines.list
			for _, m in list do
				for _, slot in m.s do
					slot.p, slot.u = "soda_can", 6
				end
			end
			list.p1.s[3].u = 1
			local key, id = MachineLogic.restockPlan(shop, layout, Products, Machines)
			t.eq(key, "p1-s3")
			t.eq(id, "soda_can")
			t.truthy(MachineLogic.ask(shop, layout, "p2", Products, Machines))
			local asked = MachineLogic.restockPlan(shop, layout, Products, Machines)
			t.eq(asked, "p2-s1")
			-- Responsável 2 não atende a máquina do responsável 1.
			list.p1.by, list.p2.by = 1, 1
			t.eq(MachineLogic.restockPlan(shop, layout, Products, Machines, nil, 2, 2), nil)
			local perBox = (Products.get("soda_can") :: any).unitsPerBox
			t.truthy(
				MachineLogic.restockApply(shop, layout, Products, Machines, "p1-s3", "soda_can")
			)
			t.eq(list.p1.s[3].u + (shop.partial.soda_can or 0), 1 + perBox)
			t.falsy(
				MachineLogic.restockApply(shop, layout, Products, Machines, "p1-s3", "chips"),
				"mercadoria de outra máquina"
			)
		end)

		t.it("pedido nunca cria mercadoria: sem estoque é recusado", function()
			local shop, layout = setup("vending_machine")
			t.falsy(MachineLogic.ask(shop, layout, "p1", Products, Machines))
			t.eq(shop.machines.list.p1.ask, nil)
		end)

		t.it("retirar devolve a mercadoria e as melhorias", function()
			local shop, layout = setup("vending_machine")
			local m = shop.machines.list.p1
			m.s[1] = { p = "soda_can", u = 15 }
			local cost = MachineLogic.upgradeCost(m, 1200, Machines) :: number
			t.eq(cost, 480)
			MachineLogic.upgrade(m, cost)
			t.eq(MachineLogic.capacity(Machines.LIST.vending_machine, m.l, Machines), 18)
			local gone = MachineLogic.reconcile(shop, {}, Products, Machines)
			t.eq(gone[1].refund, 480)
			local perBox = (Products.get("soda_can") :: any).unitsPerBox
			t.eq((shop.stock.soda_can or 0) * perBox + (shop.partial.soda_can or 0), 15)
			t.eq(#MachineLogic.reconcile(shop, {}, Products, Machines), 0, "só uma vez")
			layout.p1 = nil
		end)

		t.it("máquinas iguais dividem a procura e o excesso do terreno rende menos", function()
			local ids = {}
			for _ = 1, 40 do
				table.insert(ids, "vending_machine")
			end
			for id in Machines.LIST do
				table.insert(ids, id)
			end
			local shop, layout = shopOf(), layoutOf(table.unpack(ids))
			MachineLogic.reconcile(shop, layout, Products, Machines)
			for _, m in shop.machines.list do
				m.l = 5
				m.s[1] = { p = "soda_can", u = 1 }
			end
			local rates, total = MachineLogic.demand(shop, layout, Machines)
			t.truthy(total > Machines.FULL_PER_MIN and total < 45, `{total} por minuto`)
			local sum = 0
			for _, r in rates do
				sum += r
			end
			t.truthy(math.abs(sum - total) < 1e-6, "a soma das máquinas é o total")
			for pid, m in shop.machines.list do
				m.off = layout[pid].i ~= "vending_machine" or nil
				m.l = 1
			end
			local _, same = MachineLogic.demand(shop, layout, Machines)
			t.truthy(same < 2.4 / (1 - Machines.SAME_KIND) + 1e-6, `{same} de quarenta iguais`)
		end)

		t.it("paga o preço dela em 1 a 7 horas de estoque cheio", function()
			for id, spec in Machines.LIST do
				local margin, n = 0, 0
				if spec.play then
					margin, n = spec.play.price / (1 + Machines.SECOND_UNIT), 1
				end
				for _, p in Products.LIST :: any do
					if Machines.accepts(id, p) then
						margin += p.refPrice - p.boxCost / p.unitsPerBox
						n += 1
					end
				end
				local perMin = spec.pull * (1 + Machines.SECOND_UNIT) * margin / n
				local minutes = (Catalog.get(id) :: any).price / perMin
				t.truthy(minutes >= 60 and minutes <= 420, `{id}: {math.floor(minutes)} min`)
			end
		end)

		t.it("ficha: paga ao entrar, usa pelo tempo, sem estoque nem prêmio", function()
			local shop, layout = setup("foosball")
			local m = shop.machines.list.p1
			t.eq(#m.s, 0)
			t.truthy(MachineLogic.isValid(shop.machines))
			local sim, most, sales = MachineLogic.newSim(), 0, 0
			for _ = 1, 1200 do
				for _, e in run(shop, layout, sim, 1, fixed(0.5)) do
					if e.kind == "sale" then
						sales += 1
						t.eq(e.amount, 2)
						t.eq(e.p, nil)
					end
				end
				local using = 0
				for _, v in sim.visitors do
					using += if v.state == "take" then 1 else 0
				end
				most = math.max(most, using)
			end
			t.truthy(sales > 10, `{sales} usos`)
			t.eq(m.n, sales)
			t.eq(m.r, sales * 2)
			t.eq(m.c, 0)
			t.truthy(most <= 2, "mais gente que lugares")
			t.eq(next(shop.stock), nil)
		end)

		t.it("energia e manutenção seguem desligadas", function()
			t.eq(Machines.COSTS.energy, false)
			t.eq(Machines.COSTS.repair, false)
		end)

		t.it("perfil: aceita o que grava e recusa o que foi mexido", function()
			local shop = setup("vending_machine")
			t.truthy(MachineLogic.isValid(nil))
			t.truthy(MachineLogic.isValid(shop.machines))
			local m = shop.machines.list.p1
			MachineLogic.record(m, 1, 6, 4, 100, Machines)
			t.truthy(MachineLogic.isValid(shop.machines))
			m.l = 9
			t.falsy(MachineLogic.isValid(shop.machines))
			m.l, m.r = 1, 0 / 0
			t.falsy(MachineLogic.isValid(shop.machines))
			m.r = 0
			m.s[1].u = -3
			t.falsy(MachineLogic.isValid(shop.machines))
		end)

		t.it("duas vendas no mesmo passo: cada uma com o seu número", function()
			local shop, layout = shopOf(), layoutOf("vending_machine", "vending_machine")
			MachineLogic.reconcile(shop, layout, Products, Machines)
			local sim = MachineLogic.newSim()
			for id, pid in { "p1", "p2" } do
				shop.machines.list[pid].s[1] = { p = "soda_can", u = 5 }
				table.insert(sim.visitors, {
					id = id,
					pid = pid,
					state = "serve",
					t = 0,
					waited = 0,
					slot = 1,
					p = "soda_can",
					u = 1,
				})
			end
			local seen, sales = {}, 0
			local events =
				MachineLogic.step(sim, shop, layout, 1, fixed(0), Products, Machines, 100)
			for _, e in events do
				if e.kind == "sale" then
					sales += 1
					t.eq(seen[e.n], nil)
					seen[e.n] = true
				end
			end
			t.eq(sales, 2)
			-- Retirar, desfazer e retirar de novo: devoluções com números diferentes.
			local one = MachineLogic.reconcile(shop, {}, Products, Machines)
			MachineLogic.reconcile(shop, layout, Products, Machines)
			local two = MachineLogic.reconcile(shop, {}, Products, Machines)
			for _, a in one do
				for _, b in two do
					t.truthy(a.n ~= b.n)
				end
			end
		end)
	end)
end
