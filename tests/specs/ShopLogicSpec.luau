--!strict
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Catalog = require("../../src/shared/Config/Catalog")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")

local function newShop(): any
	return {
		stock = {},
		deliveries = {},
		lotSeq = 0,
		shelves = {},
		open = false,
		rating = { avg = 0, n = 0 },
		stats = { sales = 0, units = 0, customers = 0, lost = 0 },
		prices = {},
		xp = 0,
		level = 1,
	}
end

local function store(): { [string]: any }
	return {
		door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
		till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
		s1 = { i = "shelf", x = 3, z = 3, r = 0, t = 1 },
		s2 = { i = "shelf_wide", x = 5, z = 3, r = 0, t = 1 },
		f1 = { i = "fridge", x = 8, z = 3, r = 0, t = 1 },
	}
end

-- Gerador determinístico (LCG) para os testes.
local function rngFrom(seed: number): () -> number
	local state = seed
	return function()
		state = (state * 1103515245 + 12345) % 2147483648
		return state / 2147483648
	end
end

local function run(sim, shop, layout, seconds, rng)
	local all = {}
	for _ = 1, seconds * 2 do
		for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, Store) do
			table.insert(all, e)
		end
	end
	return all
end

local function unitsOnShelves(shop): number
	local n = 0
	for _, s in shop.shelves do
		n += s.u
	end
	return n
end

return function(t)
	t.describe("ShopLogic caixas na mão e funcionários", function()
		t.it("caminho longo: funcionário que avança não desiste; parado 20 s desiste", function()
			-- Doca longe do depósito: 2 min andando, sempre com progresso.
			for elapsed = 0, 120, 5 do
				t.falsy(ShopLogic.staffGiveUp(1, elapsed, true), `desistiu aos {elapsed} s`)
			end
			t.truthy(ShopLogic.staffGiveUp(21, 30, true), "parado (bloqueado) desiste")
			t.truthy(ShopLogic.staffGiveUp(0, 10, false), "parou sem chegar desiste")
			t.truthy(ShopLogic.staffGiveUp(0, 241, true), "limite de segurança")
		end)

		t.it("repõe com a caixa da mão; sobra fica na mão", function()
			local shop = newShop()
			shop.hand = { p = "pasta", u = 20 }
			shop.shelves.s1 = { p = "pasta", u = 40 } -- prateleira de 48
			local ok, _, units = ShopLogic.fillFromHand(shop, store(), "s1", Products, Store)
			t.truthy(ok)
			t.eq(units, 8)
			t.eq(shop.hand.u, 12)
			t.eq(select(2, ShopLogic.fillFromHand(shop, store(), "s1", Products, Store)), "full")
			t.eq(
				select(2, ShopLogic.fillFromHand(shop, store(), "f1", Products, Store)),
				"wrong_display"
			)
			-- Gôndola larga: o pid do item não é expositor; as seções são.
			t.eq(
				select(2, ShopLogic.fillFromHand(shop, store(), "s2", Products, Store)),
				"not_display"
			)
			ShopLogic.fillFromHand(shop, store(), "s2-s1", Products, Store)
			t.eq(shop.hand, nil)
			t.eq(shop.shelves["s2-s1"].u, 12)
		end)

		t.it("repositor leva uma caixa ao expositor mais vazio", function()
			local shop = newShop()
			shop.stock = { pasta = 3 }
			local pid, productId = ShopLogic.restockOne(shop, store(), Products, Store)
			t.truthy(pid ~= nil)
			t.eq(productId, "pasta")
			t.eq(shop.stock.pasta, 2)
			t.eq(unitsOnShelves(shop), 20)
		end)

		t.it("repositor completa a prateleira e guarda a sobra", function()
			local shop = newShop()
			shop.stock = { pasta = 1 }
			shop.shelves.s1 = { p = "pasta", u = 30 } -- cabem 18 de 20
			local layout = store()
			layout.s2 = nil
			local pid = ShopLogic.restockOne(shop, layout, Products, Store)
			t.eq(pid, "s1")
			t.eq(shop.shelves.s1.u, 48)
			t.eq(shop.partial.pasta, 2)
			t.eq(shop.stock.pasta, nil)
		end)

		t.it("repositor só mexe no estoque quando chega (plano + aplicação)", function()
			local shop = newShop()
			shop.stock = { pasta = 1 }
			local layout = store()
			layout.s2 = nil
			local pid, id = ShopLogic.restockPlan(shop, layout, Products, Store)
			t.eq(pid, "s1")
			t.eq(id, "pasta")
			t.eq(shop.stock.pasta, 1) -- o plano não move nada
			t.eq(shop.shelves.s1, nil)
			-- Enquanto ele anda, o dono pega a última caixa: a entrega falha sem criar unidades.
			shop.stock.pasta = nil
			t.falsy(ShopLogic.restockApply(shop, layout, Products, Store, "s1", "pasta"))
			t.eq(shop.shelves.s1, nil)
			-- Expositor vendido no meio do caminho: também falha.
			shop.stock.pasta = 1
			layout.s1 = nil
			t.falsy(ShopLogic.restockApply(shop, layout, Products, Store, "s1", "pasta"))
			t.eq(shop.stock.pasta, 1)
		end)

		t.it(
			"dois repositores não vão ao mesmo expositor; procura sem estoque tem prioridade",
			function()
				local shop = newShop()
				shop.stock = { pasta = 3, rice_bag = 3 }
				local layout = store()
				local first = ShopLogic.restockPlan(shop, layout, Products, Store)
				t.truthy(first)
				local second = ShopLogic.restockPlan(
					shop,
					layout,
					Products,
					Store,
					{ [first :: string] = true }
				)
				t.truthy(second and second ~= first, "segundo repositor pega outro expositor")
				t.eq(
					ShopLogic.restockPlan(
						shop,
						layout,
						Products,
						Store,
						{ s1 = true, ["s2-s1"] = true, ["s2-s2"] = true, f1 = true }
					),
					nil
				)
				-- Os dois vazios empatam; o produto que clientes procuraram vai primeiro.
				local _, plain = ShopLogic.restockPlan(shop, layout, Products, Store)
				local other = if plain == "pasta" then "rice_bag" else "pasta"
				local _, wanted =
					ShopLogic.restockPlan(shop, layout, Products, Store, nil, { [other] = 2 })
				t.eq(wanted, other)
				-- Peça que ordem aberta espera fica no depósito.
				t.eq(
					ShopLogic.restockPlan(
						shop,
						layout,
						Products,
						Store,
						nil,
						nil,
						{ pasta = 1, rice_bag = 1 }
					),
					nil
				)
			end
		)

		t.it("expositor com produto fixo: repositor e mão respeitam a escolha", function()
			local shop = newShop()
			shop.stock = { pasta = 2, rice_bag = 2 }
			local layout = store()
			layout.s2 = nil
			t.truthy(ShopLogic.assign(shop, layout, "s1", "rice_bag", Products, Store))
			t.falsy(ShopLogic.assign(shop, layout, "s1", "soda_can", Products, Store)) -- geladeira
			t.falsy(ShopLogic.assign(shop, layout, "nada", "pasta", Products, Store))
			local pid, id = ShopLogic.restockPlan(shop, layout, Products, Store)
			t.eq(pid, "s1")
			t.eq(id, "rice_bag")
			t.falsy(ShopLogic.restockApply(shop, layout, Products, Store, "s1", "pasta"))
			shop.hand = { p = "pasta", u = 20 }
			local ok, err = ShopLogic.fillFromHand(shop, layout, "s1", Products, Store)
			t.falsy(ok)
			t.eq(err, "assigned_other")
			-- Liberar volta ao normal; vender o expositor apaga a escolha.
			t.truthy(ShopLogic.assign(shop, layout, "s1", nil, Products, Store))
			t.truthy((ShopLogic.fillFromHand(shop, layout, "s1", Products, Store)))
			ShopLogic.assign(shop, layout, "s1", "pasta", Products, Store)
			layout.s1 = nil
			ShopLogic.reconcile(shop, layout, Products, Store)
			t.eq(ShopLogic.assigned(shop, "s1"), nil)
		end)

		t.it("lotação de teste: crowdCap só muda o teto quando definido", function()
			local function peak(cap: number?): number
				local shop = newShop()
				shop.open = true
				shop.shelves.s1 = { p = "pasta", u = 999 }
				local sim = ShopLogic.newSim()
				sim.crowdCap = cap
				sim.crowdBoost = if cap then cap / Store.MAX_CUSTOMERS * 3 else nil
				local rng = rngFrom(5)
				local most = 0
				-- Só o teto conta aqui: sem a porta que fecha com a fila cheia.
				local open = setmetatable({ ENTRY_GATE = 100 }, { __index = Store })
				for _ = 1, 400 do
					ShopLogic.step(sim, shop, store(), 0.5, rng, Products, open)
					most = math.max(most, #sim.customers)
				end
				return most
			end
			t.truthy(peak(nil) <= Store.MAX_CUSTOMERS, "normal passou do teto")
			local crowd = peak(30)
			t.truthy(crowd > Store.MAX_CUSTOMERS and crowd <= 30, `lotação 30 chegou a {crowd}`)
		end)

		t.it("vagas: spotCap limita os clientes e crowdCap do teste vale antes", function()
			local function peak(spot: number?, cap: number?): number
				local shop = newShop()
				shop.open = true
				shop.shelves.s1 = { p = "pasta", u = 999 }
				local sim = ShopLogic.newSim()
				sim.spotCap, sim.crowdCap = spot, cap
				sim.crowdBoost = if cap then 4 else nil
				local rng = rngFrom(7)
				local most = 0
				for _ = 1, 400 do
					ShopLogic.step(sim, shop, store(), 0.5, rng, Products, Store)
					most = math.max(most, #sim.customers)
				end
				return most
			end
			local three = peak(3, nil)
			t.truthy(three >= 1 and three <= 3, `3 clientes a pé chegou a {three}`)
			t.truthy(peak(3, 8) > 3, "lotação de teste não valeu antes das vagas")
		end)

		t.it("varejo + cafeteria: venda dividida por produto, café demora mais", function()
			local shop = newShop()
			shop.open = true
			local layout = store()
			layout.k1 = { i = "coffee_machine", x = 10, z = 3, r = 0, t = 1 }
			shop.shelves.s1 = { p = "pasta", u = 48 }
			shop.shelves.k1 = { p = "espresso", u = 40 }
			local sim = ShopLogic.newSim()
			local rng = rngFrom(11)
			local coffee, retail, mismatch = 0, 0, 0
			for _ = 1, 600 do
				for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, Store) do
					if e.kind == "sale" and (e.amount or 0) > 0 then
						local sum = 0
						for id, v in e.byProduct or {} do
							sum += v
							if id == "espresso" then
								coffee += v
							else
								retail += v
							end
						end
						if sum ~= e.amount then
							mismatch += 1
						end
					end
				end
			end
			t.eq(mismatch, 0)
			t.truthy(coffee > 0, "ninguém comprou café")
			t.truthy(retail > 0, "ninguém comprou no varejo")
		end)

		t.it("cliente que não chega ao balcão desiste sem pagar (giveUp)", function()
			local shop = newShop()
			shop.open = true
			shop.shelves.s1 = { p = "pasta", u = 48 }
			local sim = ShopLogic.newSim()
			local rng = rngFrom(5)
			local gaveUp = 0
			for _ = 1, 400 do
				for _, c in sim.customers do
					if c.state == "paying" then
						if ShopLogic.giveUp(sim, c.id, Store) then
							gaveUp += 1
						end
					end
				end
				for _, e in ShopLogic.step(sim, shop, store(), 0.5, rng, Products, Store) do
					t.truthy(e.kind ~= "sale" or (e.amount or 0) == 0, "venda à distância")
				end
			end
			-- Quem entrou em "paying" no último passo também desiste.
			for _, c in sim.customers do
				if c.state == "paying" then
					ShopLogic.giveUp(sim, c.id, Store)
				end
			end
			t.truthy(gaveUp > 0)
			t.eq(shop.shelves.s1.u, 48) -- nada saiu do expositor
			t.eq(next(sim.lanes), nil)
		end)

		t.it("última unidade: uma só cesta leva; quem desiste devolve a reserva", function()
			local shop = newShop()
			shop.open = true
			shop.shelves.s1 = { p = "pasta", u = 1 }
			local sim = ShopLogic.newSim()
			sim.crowdCap, sim.crowdBoost = 12, 6
			local rng = rngFrom(11)
			local sold = 0
			local gaveUp = 0
			for n = 1, 600 do
				-- Alguns desistem no caixa (boneco não chegou): a unidade volta.
				if n % 7 == 0 then
					for _, c in sim.customers do
						if c.state == "paying" and ShopLogic.giveUp(sim, c.id, Store) then
							gaveUp += 1
						end
					end
				end
				for _, e in ShopLogic.step(sim, shop, store(), 0.5, rng, Products, Store) do
					if e.kind == "sale" then
						sold += e.units or 0
					end
				end
				local u = shop.shelves.s1 and shop.shelves.s1.u or 0
				local held = sim.reserved.s1 or 0
				t.truthy(held <= u, `reserva {held} maior que o estoque {u}`)
				t.truthy(u >= 0, "estoque negativo")
			end
			local left = shop.shelves.s1 and shop.shelves.s1.u or 0
			t.eq(sold + left, 1, "a unidade foi vendida uma vez ou ficou na prateleira")
			t.truthy(sold <= 1, "vendida duas vezes")
			t.truthy(gaveUp > 0 or sold == 1, "nenhuma disputa aconteceu")
		end)

		t.it("autoatendimento: vende sem funcionário só o que aceita", function()
			local own = Store.SELF_CHECKOUTS
			local function line(p: string, u: number): any
				return { p = p, u = u, price = 1, shelf = "s1" }
			end
			local market, totem = own.self_checkout, own.self_kiosk
			t.truthy(ShopLogic.laneTakes(market, { line("pasta", 6) }, Products))
			t.falsy(ShopLogic.laneTakes(market, { line("pasta", 7) }, Products))
			t.falsy(ShopLogic.laneTakes(market, { line("espresso", 1) }, Products))
			t.truthy(ShopLogic.laneTakes(totem, { line("espresso", 1) }, Products))
			t.falsy(ShopLogic.laneTakes(totem, { line("espresso", 1), line("pasta", 1) }, Products))
			t.truthy(ShopLogic.laneTakes(nil, { line("pasta", 99) }, Products))

			-- Ordem: autoatendimento primeiro, caixas depois.
			local lanes, selfLanes = ShopLogic.lanePids({
				a = { i = "checkout", x = 1, z = 1, r = 0 },
				b = { i = "self_kiosk", x = 2, z = 1, r = 0 },
				c = { i = "counter", x = 3, z = 1, r = 0 },
				d = { i = "self_checkout", x = 4, z = 1, r = 0 },
			}, Store)
			t.eq(table.concat(lanes, ","), "b,d,a,c")
			t.eq(selfLanes, 2)

			-- Ninguém no balcão: só o autoatendimento vende; totem não passa macarrão.
			for item, sells in { self_checkout = true, self_kiosk = false } do
				local shop = newShop()
				shop.open = true
				shop.shelves.s1 = { p = "pasta", u = 48 }
				local layout = store()
				for _, e in layout do
					if Store.CHECKOUTS[e.i] then
						e.i = item
					end
				end
				local sim, rng = ShopLogic.newSim(), rngFrom(11)
				local sold, limited = 0, 0
				for _ = 1, 600 do
					for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, Store, 0) do
						if e.kind == "sale" then
							sold += e.units or 0
							t.truthy((e.units or 0) <= market.units, "passou do limite")
						elseif e.cause == "selfLimit" then
							limited += 1
						end
					end
				end
				t.eq(sold > 0, sells, item)
				if not sells then
					t.truthy(limited > 0, "recusa com motivo")
					t.eq(shop.shelves.s1.u, 48)
				end
			end
		end)

		t.it("perfis de visitante e motivo verificável de quem sai sem comprar", function()
			local kinds = {}
			for id = 1, 80 do
				local k = ShopLogic.visitorKind(id, Store)
				kinds[k] = (kinds[k] or 0) + 1
			end
			t.eq(kinds.list, 50)
			t.eq(kinds.browse, 10)
			t.eq(kinds.quick, 10)
			t.eq(kinds.regular, 10)

			-- Loja sem caixa: quem pega algo sai por "noCheckout"; quem procurou
			-- produto que não existe sai por "missing" com o produto do motivo.
			local shop = newShop()
			shop.open = true
			shop.shelves.s1 = { p = "pasta", u = 48 }
			local layout = store()
			for pid, e in layout do
				if Store.CHECKOUTS[e.i] then
					layout[pid] = nil
				end
			end
			local sim = ShopLogic.newSim()
			local rng = rngFrom(11)
			local causes: { [string]: number } = {}
			for _ = 1, 400 do
				for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, Store) do
					if e.kind == "abandon" then
						t.truthy(e.cause, "desistência sem motivo")
						causes[e.cause :: string] = (causes[e.cause :: string] or 0) + 1
						if e.cause == "missing" then
							t.truthy(e.product and e.product ~= "pasta", "produto do motivo")
						end
					end
					t.truthy(e.kind ~= "sale", "venda sem caixa")
				end
			end
			t.truthy((causes.noCheckout or 0) > 0, "ninguém saiu por falta de caixa")
			t.truthy((causes.missing or 0) > 0, "ninguém saiu por não achar")
			for cause, n in causes do
				t.eq((sim.exits :: any)[cause], n)
			end
		end)

		t.it(
			"açaiteria: estação abastecida com a mão, por ml/g, só ingrediente certo",
			function()
				local shop = newShop()
				local layout = store()
				layout.ac = { i = "acai_station", x = 10, z = 3, r = 0, t = 1 }
				-- Ingrediente não entra em prateleira; produto comum não entra na estação.
				shop.hand = { p = "acai_pulp", u = 10 }
				t.eq(
					select(2, ShopLogic.fillFromHand(shop, layout, "s1", Products, Store)),
					"wrong_display"
				)
				shop.hand = { p = "pasta", u = 10 }
				t.eq(
					select(2, ShopLogic.fillFromHand(shop, layout, "ac", Products, Store)),
					"wrong_display"
				)
				-- 10 polpas de 1 L: cabem 8 (8000 ml); 2 ficam na mão.
				shop.hand = { p = "acai_pulp", u = 10 }
				local ok, _, used = ShopLogic.fillFromHand(shop, layout, "ac", Products, Store)
				t.truthy(ok)
				t.eq(used, 8)
				t.eq(shop.station.ac.acai, 8000)
				t.eq(shop.hand.u, 2)
				t.eq(select(2, ShopLogic.fillFromHand(shop, layout, "ac", Products, Store)), "full")
				-- Sem copo e sem creme: nenhum tamanho sai.
				for _, sz in ShopLogic.servable(shop, "ac", "acai") do
					t.eq(sz.n, 0, sz.id)
				end
				shop.hand = { p = "acai_cream", u = 2 }
				ShopLogic.fillFromHand(shop, layout, "ac", Products, Store)
				shop.hand = { p = "acai_cup_500", u = 1 }
				ShopLogic.fillFromHand(shop, layout, "ac", Products, Store)
				local n500 = 0
				for _, sz in ShopLogic.servable(shop, "ac", "acai") do
					if sz.id == "acai_500" then
						n500 = sz.n
					end
				end
				t.eq(n500, 10) -- creme: 1000 ml / 100 por copo
				t.truthy(ShopLogic.isValid(shop))
				shop.station.ac.acai = -1
				t.falsy(ShopLogic.isValid(shop))
			end
		)

		t.it(
			"açaiteria: clientes pedem copos, montagem baixa o estoque e vende no segmento açaí",
			function()
				local shop = newShop()
				shop.open = true
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					ac = { i = "acai_station", x = 6, z = 3, r = 0, t = 1 },
				}
				shop.station = {
					ac = {
						acai = 8000,
						cream = 3000,
						cup_300 = 25,
						cup_500 = 25,
						cup_700 = 25,
						granola = 500,
					},
				}
				t.truthy((ShopLogic.requirements(shop, layout, Store)))
				local sim = ShopLogic.newSim()
				local events = run(sim, shop, layout, 400, rngFrom(5))
				local sold, value, acaiValue = 0, 0, 0
				for _, e in events do
					if e.kind == "sale" then
						sold += e.units
						value += e.amount
						for id, v in e.byProduct do
							t.truthy(Products.get(id).recipe == "acai", id)
							t.eq(Products.businessOf(id), "acai")
							acaiValue += v
						end
					end
				end
				t.truthy(sold > 5, `copos vendidos {sold}`)
				t.eq(acaiValue, value)
				-- Estoque baixou exatamente o que a receita consome (copos = vendas).
				local st = shop.station.ac
				t.eq(75 - (st.cup_300 + st.cup_500 + st.cup_700), sold)
				t.truthy(st.acai < 8000 and st.cream < 3000)
				t.truthy(st.granola <= 500)
			end
		)

		t.it("açaiteria: tamanho desligado no cardápio nunca é vendido (QA 0ar)", function()
			local shop = newShop()
			shop.open = true
			local layout = {
				door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
				till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
				ac = { i = "acai_station", x = 6, z = 3, r = 0, t = 1 },
			}
			shop.station = {
				ac = { acai = 8000, cream = 3000, cup_300 = 25, cup_500 = 25, cup_700 = 25 },
			}
			t.truthy(ShopLogic.setMenu(shop, layout, "ac", "acai_700", false, Store))
			local sim = ShopLogic.newSim()
			local sold = 0
			for _, e in run(sim, shop, layout, 400, rngFrom(7)) do
				if e.kind == "sale" then
					for id in e.byProduct do
						t.truthy(id ~= "acai_700", "vendeu o 700 ml desligado")
						sold += 1
					end
				end
			end
			t.truthy(sold > 5, `copos vendidos {sold}`)
			t.eq(shop.station.ac.cup_700, 25, "nenhum copo de 700 ml saiu")
		end)

		t.it("açaiteria: última porção disputada; quem perde leva o tamanho menor", function()
			local shop = newShop()
			local sim = ShopLogic.newSim()
			shop.station =
				{ ac = { acai = 600, cream = 200, cup_300 = 5, cup_500 = 1, cup_700 = 0 } }
			local function customer(id)
				return {
					id = id,
					state = "paying",
					t = 0,
					wants = {},
					basket = {
						{ p = "acai_500", u = 1, price = 22, station = "ac", menu = "acai" },
					},
					missing = 0,
					waited = 0,
					expensive = 0,
					lane = id,
				}
			end
			sim.customers = { customer(1), customer(2) }
			sim.lanes = { [1] = 1, [2] = 2 }
			local layout = {
				till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
				till2 = { i = "checkout", x = 4, z = 2, r = 0, t = 1 },
				ac = { i = "acai_station", x = 6, z = 3, r = 0, t = 1 },
			}
			local events = ShopLogic.step(sim, shop, layout, 0.5, rngFrom(1), Products, Store)
			local got = {}
			for _, e in events do
				if e.kind == "sale" then
					for id in e.byProduct do
						table.insert(got, id)
					end
				end
			end
			table.sort(got)
			t.eq(table.concat(got, ","), "acai_300,acai_500")
			t.eq(shop.station.ac.cup_500, 0)
			t.eq(shop.station.ac.cup_300, 4)
		end)

		t.it(
			"açaiteria: estação vendida devolve ingredientes; repositor abastece; copo não se compra",
			function()
				local shop = newShop()
				local layout = store()
				layout.ac = { i = "acai_station", x = 10, z = 3, r = 0, t = 1 }
				shop.station = { ac = { acai = 2500, cup_300 = 30 } }
				layout.ac = nil
				ShopLogic.reconcile(shop, layout, Products, Store)
				t.eq(shop.station.ac, nil)
				t.eq(shop.partial.acai_pulp, 2) -- 2 L inteiros voltam; 500 ml se perdem
				t.eq(shop.partial.acai_cup_300, 1) -- 1 pacote de 25
				-- Repositor: depósito com creme, estação vazia (prateleiras cheias).
				layout.ac = { i = "acai_station", x = 10, z = 3, r = 0, t = 1 }
				shop.partial = nil
				shop.stock = { acai_cream = 1 }
				local pid, productId = ShopLogic.restockOne(shop, layout, Products, Store)
				t.eq(pid, "ac")
				t.eq(productId, "acai_cream")
				t.eq(shop.station.ac.cream, 3000) -- 6 de 10 couberam
				t.eq(shop.partial.acai_cream, 4)
				-- Pedido de fornecedor por copo montado: recusado.
				local StockLogic = require("../../src/shared/Logic/StockLogic")
				local cfg = setmetatable({ get = Products.get }, { __index = Store })
				local ok, err = StockLogic.validateOrder(shop, layout, "acai_500", 1, 10, 1e6, cfg)
				t.falsy(ok)
				t.eq(err, "unknown_product")
			end
		)

		t.it(
			"sorveteria e lanchonete: mesmas estações de receita, relatórios próprios, remoções",
			function()
				local shop = newShop()
				shop.open = true
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					ice = { i = "icecream_freezer", x = 6, z = 3, r = 0, t = 1 },
					gr = { i = "griddle", x = 9, z = 3, r = 0, t = 1 },
				}
				-- Enche pela mão, como o jogador faria (todos os ingredientes).
				for _, p in Products.LIST do
					if p.ingredient and (p.category == "icecream" or p.category == "snack") then
						shop.hand = { p = p.id, u = p.unitsPerBox }
						local ok = ShopLogic.fillFromHand(
							shop,
							layout,
							if p.category == "icecream" then "ice" else "gr",
							Products,
							Store
						)
						t.truthy(ok, p.id)
					end
				end
				shop.hand = nil
				-- Ingrediente de lanche não entra no freezer de sorvete.
				shop.hand = { p = "snack_patties", u = 1 }
				t.eq(
					select(2, ShopLogic.fillFromHand(shop, layout, "ice", Products, Store)),
					"wrong_display"
				)
				shop.hand = nil
				local before = table.clone(shop.station.gr)
				local sim = ShopLogic.newSim()
				local events = run(sim, shop, layout, 600, rngFrom(23))
				local byBiz = {}
				for _, e in events do
					if e.kind == "sale" then
						for id, v in e.byProduct do
							local biz = Products.businessOf(id)
							byBiz[biz] = (byBiz[biz] or 0) + v
						end
					end
				end
				t.truthy((byBiz.icecream or 0) > 0, "vendeu sorvete")
				t.truthy((byBiz.snack or 0) > 0, "vendeu lanche")
				-- Cada lanche gasta um pão (de hambúrguer ou de cachorro-quente).
				local gr = shop.station.gr
				local buns = (before.bun - gr.bun) + (before.hotdog_bun - gr.hotdog_bun)
				t.truthy(buns > 0)
				t.truthy(gr.patty <= before.patty and gr.sausage <= before.sausage)
			end
		)

		t.it(
			"restaurante: fogão de pratos monta por receita e vende no negócio restaurante",
			function()
				local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")
				local shop = newShop()
				shop.open = true
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					kl = { i = "kitchen_line", x = 6, z = 3, r = 0, t = 1 },
				}
				for _, p in Products.LIST do
					if p.ingredient and p.category == "meals" then
						shop.hand = { p = p.id, u = p.unitsPerBox }
						t.truthy(ShopLogic.fillFromHand(shop, layout, "kl", Products, Store), p.id)
					end
				end
				shop.hand = nil
				-- Cada prato custa menos que o preço de venda (margem positiva).
				for _, size in RecipeLogic.DISH.sizes do
					local cost = 0
					for k, q in RecipeLogic.needs(RecipeLogic.DISH, { size = size.id }) do
						cost += q * RecipeLogic.DISH.cost[k]
					end
					t.truthy(cost > 0 and cost < size.price * 0.5, size.id)
				end
				local before = table.clone(shop.station.kl)
				local events = run(ShopLogic.newSim(), shop, layout, 600, rngFrom(29))
				local sold = 0
				for _, e in events do
					if e.kind == "sale" then
						for id, v in e.byProduct do
							if Products.businessOf(id) == "restaurant" then
								sold += v
							end
						end
					end
				end
				t.truthy(sold > 0, "vendeu prato")
				-- Cada prato gasta um prato descartável e arroz ou massa.
				local kl = shop.station.kl
				t.truthy(before.plate - kl.plate > 0)
				t.truthy(kl.rice < before.rice or kl.pasta < before.pasta)
				-- Sem prato: indisponível antes de pagar.
				local stock = table.clone(kl)
				stock.plate = 0
				t.eq(
					select(2, RecipeLogic.check(stock, RecipeLogic.DISH, { size = "dish_pf" })),
					"no_cup"
				)
			end
		)

		t.it("receita com remoção: sem tomate não baixa tomate", function()
			local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")
			local stock = { bun = 2, patty = 2, cheese = 2, lettuce = 100, tomato = 100 }
			local res = RecipeLogic.assemble(
				stock,
				RecipeLogic.SNACK,
				{ size = "snack_salad", remove = { tomato = true } }
			)
			t.truthy(res)
			t.eq(stock.tomato, 100)
			t.eq(stock.lettuce, 80)
			t.eq(stock.bun, 1)
			-- Sem pão: indisponível antes de pagar.
			stock.bun = 0
			t.eq(
				select(2, RecipeLogic.check(stock, RecipeLogic.SNACK, { size = "snack_burger" })),
				"no_cup"
			)
		end)

		t.it(
			"moda: dois provadores para três clientes; o terceiro espera; devolvido volta à arara",
			function()
				local shop = newShop()
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					r1 = { i = "clothes_rack", x = 5, z = 3, r = 0, t = 1 },
					c1 = { i = "fitting_room", x = 9, z = 3, r = 0, t = 1 },
					c2 = { i = "fitting_room", x = 10, z = 3, r = 0, t = 1 },
				}
				shop.shelves.r1 = { p = "fashion_jeans_m", u = 10 }
				local sim = ShopLogic.newSim()
				for id = 1, 3 do
					table.insert(sim.customers, {
						id = id,
						state = "shopping",
						t = 0,
						wants = {},
						basket = { { p = "fashion_jeans_m", u = 1, price = 65, shelf = "r1" } },
						missing = 0,
						waited = 0,
						expensive = 0,
					})
					sim.reserved.r1 = (sim.reserved.r1 or 0) + 1
				end
				-- Ninguém leva: tudo o que foi provado volta para a arara.
				local cfg = setmetatable({ FIT_KEEP_CHANCE = 0 }, { __index = Store })
				local rng = rngFrom(3)
				ShopLogic.step(sim, shop, layout, 0.1, rng, Products, cfg)
				local events = ShopLogic.step(sim, shop, layout, 0.1, rng, Products, cfg)
				local fits = {}
				for _, e in events do
					if e.kind == "fit" then
						table.insert(fits, e.cabin)
					end
				end
				table.sort(fits)
				t.eq(table.concat(fits, ","), "c1,c2")
				t.eq(sim.customers[3].state, "fitWait")
				-- Sai o primeiro: o terceiro entra no provador liberado.
				local returned = 0
				for _ = 1, 80 do
					for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, cfg) do
						if e.kind == "fitDone" then
							returned += e.returned
						end
					end
				end
				t.eq(returned, 3)
				t.eq(shop.shelves.r1.u, 10) -- nada baixou
				t.eq(sim.reserved.r1, nil) -- reservas reconciliadas
				t.eq(ShopLogic.available(sim, shop, "r1"), 10)
				t.eq(next(sim.cabins), nil)
			end
		)

		t.it(
			"moda: quem leva a peça paga no caixa; provador removido não prende ninguém",
			function()
				local shop = newShop()
				shop.open = true
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					r1 = { i = "clothes_rack", x = 5, z = 3, r = 0, t = 1 },
					c1 = { i = "fitting_room", x = 9, z = 3, r = 0, t = 1 },
				}
				shop.shelves.r1 = { p = "fashion_tshirt_m", u = 36 }
				local sim = ShopLogic.newSim()
				local events = run(sim, shop, layout, 300, rngFrom(8))
				local sold, fitted = 0, 0
				for _, e in events do
					if e.kind == "sale" then
						sold += e.units
					elseif e.kind == "fit" then
						fitted += 1
					end
				end
				t.truthy(fitted > 0, "usaram o provador")
				t.truthy(sold > 0, "venderam camisetas")
				t.eq(shop.shelves.r1.u, 36 - sold)
				layout.c1 = nil
				ShopLogic.step(sim, shop, layout, 0.1, rngFrom(9), Products, Store)
				t.eq(sim.cabins and sim.cabins.c1, nil)
			end
		)

		t.it(
			"joalheria: kit baixa cada componente uma vez; desistência devolve tudo sem cópia",
			function()
				local shop = newShop()
				shop.open = true
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					j1 = { i = "jewel_case", x = 5, z = 3, r = 0, t = 1 },
					j2 = { i = "jewel_case", x = 7, z = 3, r = 0, t = 1 },
					j3 = { i = "jewel_case", x = 9, z = 3, r = 0, t = 1 },
					j4 = { i = "jewel_case", x = 11, z = 3, r = 0, t = 1 },
				}
				shop.shelves.j1 = { p = "jewel_chain", u = 1 }
				shop.shelves.j2 = { p = "jewel_pendant", u = 1 }
				shop.shelves.j3 = { p = "jewel_earrings", u = 1 }
				shop.shelves.j4 = { p = "jewel_giftbox", u = 1 }
				local sim = ShopLogic.newSim()
				-- Dois clientes querem o último kit: só um reserva.
				for id = 1, 2 do
					table.insert(sim.customers, {
						id = id,
						state = "walkIn",
						t = 0,
						wants = { "kit_gift" },
						basket = {},
						missing = 0,
						waited = 0,
						expensive = 0,
					})
				end
				local cfg = setmetatable({ IMPULSE_CHANCE = 0 }, { __index = Store })
				ShopLogic.step(sim, shop, layout, 0.1, rngFrom(2), Products, cfg)
				local a, b = sim.customers[1], sim.customers[2]
				t.eq(#a.basket, 1)
				t.eq(#b.basket, 0)
				t.eq(b.missing, 1)
				for _, pid in { "j1", "j2", "j3", "j4" } do
					t.eq(ShopLogic.available(sim, shop, pid), 0, pid)
				end
				-- O primeiro desiste: tudo volta, nenhum kit novo aparece.
				t.truthy(ShopLogic.giveUp(sim, 1, Store))
				for _, pid in { "j1", "j2", "j3", "j4" } do
					t.eq(ShopLogic.available(sim, shop, pid), 1, pid)
					t.eq(shop.shelves[pid].u, 1, pid)
				end
				t.eq(next(sim.reserved), nil)
				-- Outro compra de verdade: cada peça sai exatamente uma vez.
				sim = ShopLogic.newSim()
				table.insert(sim.customers, {
					id = 9,
					state = "walkIn",
					t = 0,
					wants = { "kit_gift" },
					basket = {},
					missing = 0,
					waited = 0,
					expensive = 0,
				})
				local sale
				for _ = 1, 200 do
					for _, e in ShopLogic.step(sim, shop, layout, 0.5, rngFrom(4), Products, cfg) do
						if e.kind == "sale" and e.id == 9 then
							sale = e
						end
					end
				end
				t.truthy(sale)
				t.eq(sale.amount, 310)
				t.eq(sale.byProduct.kit_gift, 310)
				for _, pid in { "j1", "j2", "j3", "j4" } do
					t.eq(shop.shelves[pid].u, 0, pid)
				end
			end
		)

		t.it(
			"eletrônicos: aparelho exposto fica na mesa; lacrado e acessórios saem do depósito",
			function()
				local shop = newShop()
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					d1 = { i = "demo_table", x = 5, z = 3, r = 0, t = 1 },
				}
				shop.shelves.d1 = { p = "elec_phone_a", u = 1 }
				shop.stock = { elec_phone_a = 1, acc_film = 1, acc_case = 1 }
				local sim = ShopLogic.newSim()
				local function buyer(id)
					return {
						id = id,
						state = "walkIn",
						t = 0,
						wants = { "elec_phone_a" },
						basket = {},
						missing = 0,
						waited = 0,
						expensive = 0,
					}
				end
				table.insert(sim.customers, buyer(1))
				-- Sempre leva os acessórios neste teste.
				local cfg = setmetatable(
					{ ADDON_CHANCE = 1, IMPULSE_CHANCE = 0 },
					{ __index = Store }
				)
				local sale
				for _ = 1, 200 do
					for _, e in ShopLogic.step(sim, shop, layout, 0.5, rngFrom(6), Products, cfg) do
						if e.kind == "sale" and e.id == 1 then
							sale = e
						end
					end
				end
				t.truthy(sale)
				t.eq(sale.byProduct.elec_phone_a, 1050)
				t.eq(sale.byProduct.acc_film, 20)
				t.eq(sale.byProduct.acc_case, 33)
				t.eq(shop.shelves.d1.u, 1) -- o da mesa continua lá
				t.eq(shop.partial.elec_phone_a, 3) -- caixa de 4 aberta: 1 saiu
				t.eq(shop.partial.acc_film, 19)
				t.eq(shop.partial.acc_case, 19)
				t.eq(next(sim.depot or {}), nil)
				-- Sem lacrado no depósito: a mesa não vende o mostruário.
				shop.stock, shop.partial = {}, {}
				table.insert(sim.customers, buyer(2))
				ShopLogic.step(sim, shop, layout, 0.5, rngFrom(7), Products, cfg)
				local c2
				for _, c in sim.customers do
					if c.id == 2 then
						c2 = c
					end
				end
				t.eq(#c2.basket, 0)
				t.eq(c2.missing, 1)
				t.eq(shop.shelves.d1.u, 1)
			end
		)

		t.it("com centenas de SKUs no catálogo, clientes procuram o que está exposto", function()
			local shop = newShop()
			shop.open = true
			local layout = store()
			shop.shelves.s1 = { p = "pasta", u = 48 }
			shop.shelves.f1 = { p = "soda_can", u = 60 }
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, layout, 300, rngFrom(11))
			local total, n = 0, 0
			for _, e in events do
				if e.kind == "sale" and e.stars then
					total += e.stars
					n += 1
				end
			end
			t.truthy(#Products.LIST > 200)
			t.truthy(n > 5, `vendas {n}`)
			t.truthy(total / n >= 3.5, `nota média {total / n}`)
		end)

		t.it(
			"restaurante: come na mesa, mesa fica suja, limpar libera; sem mesa leva para viagem",
			function()
				local shop = newShop()
				shop.open = true
				local layout = {
					door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
					till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
					k1 = { i = "stove", x = 3, z = 3, r = 0, t = 1 },
					m1 = { i = "table", x = 8, z = 8, r = 0, t = 1 },
				}
				shop.shelves.k1 = { p = "meal_pf", u = 30 }
				local sim = ShopLogic.newSim()
				local events = run(sim, shop, layout, 240, rngFrom(7))
				local dine, dirty, sales = 0, 0, 0
				for _, e in events do
					if e.kind == "dine" then
						dine += 1
						t.eq(e.table, "m1")
					elseif e.kind == "dirty" then
						dirty += 1
					elseif e.kind == "sale" and (e.amount or 0) > 0 then
						sales += 1
					end
				end
				t.truthy(dine >= 1, `comeram {dine}`)
				t.truthy(dirty >= 1, `sujaram {dirty}`)
				-- Mesa suja não recebe ninguém até limpar (4 lugares, uma mesa).
				t.truthy(dine <= 4 * (dirty + 1), `{dine} refeições para {dirty} sujeiras`)
				t.truthy(sales > dine, "depois da mesa suja, os outros levam para viagem")
				t.truthy(sim.dirty and sim.dirty.m1, "mesa continua suja")
				t.truthy(ShopLogic.clean(sim, "m1"))
				t.falsy(ShopLogic.clean(sim, "m1"))
				t.eq((ShopLogic.freeSeat(sim, layout, Store)), "m1")
				-- Mesa do andar onde pagou primeiro (restaurante do 3º piso).
				local up = table.clone(layout)
				up.m9 = { i = "table", x = 20, z = 20, r = 0, t = 1, f = 2 }
				t.eq((ShopLogic.freeSeat(sim, up, Store, 2)), "m9")
				t.eq((ShopLogic.freeSeat(sim, up, Store, 0)), "m1")
				t.eq(Products.businessOf("meal_pf"), "restaurant")
			end
		)

		t.it("expositor em andar sem escada não vende nem recebe reposição", function()
			local shop = newShop()
			shop.open = true
			shop.stock = { pasta = 3 }
			local layout = store()
			layout.s1.f = 1
			layout.s2 = nil
			shop.shelves.s1 = { p = "pasta", u = 48 }
			t.eq(ShopLogic.restockPlan(shop, layout, Products, Store), nil)
			local sim = ShopLogic.newSim()
			local rng = rngFrom(4)
			local sales = 0
			for _ = 1, 300 do
				for _, e in ShopLogic.step(sim, shop, layout, 0.5, rng, Products, Store) do
					if e.kind == "sale" and (e.units or 0) > 0 then
						sales += 1
					end
				end
			end
			t.eq(sales, 0)
			-- Com escada no térreo, o 1º andar entra no jogo.
			layout.st = { i = "stairs", x = 12, z = 6, f = 0, r = 0, t = 1 }
			t.truthy(ShopLogic.reachableFloors(layout, Store)[1])
			shop.shelves.s1.u = 20
			t.eq((ShopLogic.restockPlan(shop, layout, Products, Store)), "s1")
		end)

		t.it("pagamento espera o cliente chegar ao balcão (hold)", function()
			local shop = newShop()
			shop.open = true
			shop.shelves.s1 = { p = "pasta", u = 48 }
			local sim = ShopLogic.newSim()
			local rng = rngFrom(5)
			local sales = 0
			for _ = 1, 400 do
				for _, c in sim.customers do
					if c.state == "paying" then
						c.hold = true
					end
				end
				for _, e in ShopLogic.step(sim, shop, store(), 0.5, rng, Products, Store) do
					if e.kind == "sale" then
						sales += 1
					end
				end
			end
			t.eq(sales, 0)
		end)

		t.it("sem ninguém no caixa a fila não anda", function()
			local shop = newShop()
			shop.open = true
			shop.shelves.s1 = { p = "pasta", u = 48 }
			local sim = ShopLogic.newSim()
			local rng = rngFrom(3)
			local sales = 0
			for _ = 1, 240 do
				for _, e in ShopLogic.step(sim, shop, store(), 0.5, rng, Products, Store, 0) do
					if e.kind == "sale" then
						sales += 1
					end
				end
			end
			t.eq(sales, 0)
		end)
	end)

	t.describe("ShopLogic (prateleiras, loja e clientes)", function()
		t.it("expositores e caixas existem no catálogo de construção", function()
			for id in Store.DISPLAYS do
				t.truthy(Catalog.get(id), id)
			end
			for id in Store.CHECKOUTS do
				t.truthy(Catalog.get(id), id)
			end
			for id in Store.DOORS do
				t.truthy(Catalog.get(id), id)
			end
		end)

		t.it("repor leva caixas inteiras do depósito, respeitando tipo e capacidade", function()
			local shop = newShop()
			shop.stock = { soda_can = 10, pasta = 1 }
			local layout = store()
			local ok, err = ShopLogic.stockShelf(shop, layout, "s1", "soda_can", Products, Store)
			t.falsy(ok)
			t.eq(err, "wrong_display")
			local ok2, _, units =
				ShopLogic.stockShelf(shop, layout, "f1", "soda_can", Products, Store)
			t.truthy(ok2)
			t.eq(units, 60) -- 5 caixas de 12 na geladeira de 60
			t.eq(shop.stock.soda_can, 5)
			local _, err3 = ShopLogic.stockShelf(shop, layout, "f1", "soda_can", Products, Store)
			t.eq(err3, "full")
			t.truthy(ShopLogic.stockShelf(shop, layout, "s1", "pasta", Products, Store))
			t.eq(shop.stock.pasta, nil)
			local _, err4 = ShopLogic.stockShelf(shop, layout, "s1", "pasta", Products, Store)
			t.eq(err4, "no_stock")
			local _, err5 = ShopLogic.stockShelf(shop, layout, "door", "pasta", Products, Store)
			t.eq(err5, "not_display")
		end)

		t.it("repor tudo preenche cada expositor com produto compatível", function()
			local shop = newShop()
			shop.stock = { cookies = 10, juice_box = 3, ice_cream = 2 }
			local total = ShopLogic.restockAll(shop, store(), Products, Store)
			t.truthy(total > 0)
			t.eq(shop.shelves.s1.p, "cookies")
			t.eq(shop.shelves.f1.p, "juice_box")
			t.eq(shop.shelves.s1.u, 48)
		end)

		t.it("abrir exige porta, caixa e algo exposto", function()
			local shop = newShop()
			local layout = store()
			local ok, req = ShopLogic.requirements(shop, layout, Store)
			t.falsy(ok)
			t.truthy(req.door and req.checkout)
			t.falsy(req.stocked)
			shop.stock = { pasta = 2 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			t.truthy(ShopLogic.requirements(shop, layout, Store))
			layout.till = nil
			t.falsy(ShopLogic.requirements(shop, layout, Store))
		end)

		t.it("loja fechada não recebe clientes", function()
			local shop = newShop()
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, store(), 120, rngFrom(1))
			t.eq(#events, 0)
		end)

		t.it("clientes compram, pagam e as unidades vendidas batem com a receita", function()
			local shop = newShop()
			local layout = store()
			shop.stock = { pasta = 10, cookies = 10, soda_can = 10 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			shop.open = true
			local before = unitsOnShelves(shop)
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, layout, 600, rngFrom(42))
			local sold, revenue, sales = 0, 0, 0
			for _, e in events do
				if e.kind == "sale" then
					sales += 1
					sold += e.units :: number
					revenue += e.amount :: number
					t.truthy((e.stars :: number) >= 1 and (e.stars :: number) <= 5)
				end
			end
			t.truthy(sales > 10, `vendas: {sales}`)
			-- O que saiu das prateleiras (perfil) = exatamente o que foi pago.
			t.eq(before - unitsOnShelves(shop), sold)
			t.truthy(revenue > 0)
			t.truthy(#sim.customers <= Store.MAX_CUSTOMERS)
		end)

		t.it("sem caixa os clientes desistem e devolvem tudo à prateleira", function()
			local shop = newShop()
			local layout = store()
			shop.stock = { pasta = 10 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			layout.till = nil
			shop.open = true
			local before = unitsOnShelves(shop)
			local sim = ShopLogic.newSim()
			local events = run(sim, shop, layout, 300, rngFrom(7))
			for _, e in events do
				t.truthy(e.kind ~= "sale", "não há venda sem caixa")
			end
			ShopLogic.closeAll(sim)
			t.eq(unitsOnShelves(shop), before)
		end)

		t.it("dono sai: o que não foi pago continua na prateleira", function()
			local shop = newShop()
			local layout = store()
			shop.stock = { pasta = 10, cookies = 10 }
			ShopLogic.restockAll(shop, layout, Products, Store)
			shop.open = true
			local before = unitsOnShelves(shop)
			local sim = ShopLogic.newSim()
			local sold = 0
			for _, e in run(sim, shop, layout, 40, rngFrom(3)) do
				if e.kind == "sale" then
					sold += e.units :: number
				end
			end
			ShopLogic.closeAll(sim)
			t.eq(unitsOnShelves(shop) + sold, before)
			t.eq(next(sim.reserved), nil)
		end)

		t.it("prateleira vendida devolve caixas inteiras ao depósito", function()
			local shop = newShop()
			shop.shelves = { gone = { p = "pasta", u = 45 } }
			ShopLogic.reconcile(shop, store(), Products, Store)
			t.eq(shop.shelves.gone, nil)
			t.eq(shop.stock.pasta, 2) -- 45 un. = 2 caixas de 20 (5 avulsas se perdem)
		end)

		t.it("preço tabelado: ignora ajustes legados e recusa toda alteração", function()
			local shop = newShop()
			local soda = Products.get("soda_can")
			shop.prices.soda_can = 40
			t.eq(ShopLogic.unitPrice(shop, soda), soda.refPrice)
			t.eq(ShopLogic.pricePct(shop, "soda_can"), 0)
			t.falsy(ShopLogic.setPrice(shop, "soda_can", 40, Products, Store))
			t.falsy(ShopLogic.setPrice(shop, "soda_can", -20, Products, Store))
			t.falsy(ShopLogic.setPrice(shop, "soda_can", 0, Products, Store))
			t.eq(shop.prices.soda_can, 40)
		end)

		t.it("valores antigos não influenciam demanda nem receita", function()
			local function simulate(pct)
				local shop = newShop()
				local layout = store()
				shop.stock = { pasta = 10, cookies = 10, soda_can = 10 }
				ShopLogic.restockAll(shop, layout, Products, Store)
				for _, id in { "pasta", "cookies", "soda_can" } do
					shop.prices[id] = pct
				end
				shop.open = true
				local sim = ShopLogic.newSim()
				local units = 0
				local revenue = 0
				for _, e in run(sim, shop, layout, 400, rngFrom(99)) do
					if e.kind == "sale" then
						units += e.units :: number
						revenue += e.amount :: number
					end
				end
				return units, ShopLogic.arrivalsPerMinute(shop, Store), revenue
			end
			local cheapUnits, cheapRate, cheapRevenue = simulate(-20)
			local dearUnits, dearRate, dearRevenue = simulate(40)
			t.eq(cheapUnits, dearUnits)
			t.eq(cheapRate, dearRate)
			t.eq(cheapRevenue, dearRevenue)
		end)

		t.it("nível da loja: XP 100·n^1,6 e mais clientes por nível", function()
			local shop = newShop()
			t.eq(ShopLogic.xpForLevel(1), 100)
			t.eq(ShopLogic.addXp(shop, 99, Store), 0)
			t.eq(ShopLogic.addXp(shop, 1, Store), 1)
			t.eq(shop.level, 2)
			t.eq(shop.xp, 0)
			local before = ShopLogic.arrivalsPerMinute(shop, Store)
			shop.level = 5
			t.truthy(ShopLogic.arrivalsPerMinute(shop, Store) > before)
		end)

		t.it("gôndola larga: duas seções com produtos diferentes, espaço dividido", function()
			local shop = newShop()
			shop.stock = { pasta = 5, rice_bag = 5 }
			local layout = store()
			local pids = {}
			for _, d in ShopLogic.displays(layout, Store) do
				pids[d.pid] = d.units
			end
			t.eq(pids.s2, nil)
			t.eq(pids["s2-s1"], 48)
			t.eq(pids["s2-s2"], 48)
			t.eq(pids["s2-s3"], nil)
			t.truthy(ShopLogic.stockShelf(shop, layout, "s2-s1", "pasta", Products, Store))
			t.truthy(ShopLogic.stockShelf(shop, layout, "s2-s2", "rice_bag", Products, Store))
			t.eq(shop.shelves["s2-s1"].p, "pasta")
			t.eq(shop.shelves["s2-s2"].p, "rice_bag")
			t.truthy(shop.shelves["s2-s1"].u <= 48)
			-- Gôndola vendida: as duas seções voltam ao depósito.
			layout.s2 = nil
			local before = (shop.stock.pasta or 0) + (shop.stock.rice_bag or 0)
			ShopLogic.reconcile(shop, layout, Products, Store)
			t.eq(shop.shelves["s2-s1"], nil)
			t.eq(shop.shelves["s2-s2"], nil)
			t.truthy((shop.stock.pasta or 0) + (shop.stock.rice_bag or 0) > before)
		end)

		t.it("custo aberta por minuto cresce com os expositores", function()
			t.eq(
				ShopLogic.openCostPerMinute(store(), Store),
				Store.OPEN_COST_BASE_PER_MIN + 3 * Store.OPEN_COST_PER_DISPLAY_PER_MIN
			)
		end)

		t.it("custo por negócio soma o custo total; arara vazia é da moda", function()
			local DemoMall = require("../../src/shared/Config/DemoMall")
			local StaffLogic = require("../../src/shared/Logic/StaffLogic")
			local layout = {}
			for n, e in DemoMall.entries() do
				layout[`p{n}`] = e
			end
			local parts = ShopLogic.openCostByBusiness(layout, Store, { shelves = {} }, Products)
			local sum = 0
			for _, v in parts do
				sum += v
			end
			t.eq(sum, ShopLogic.openCostPerMinute(layout, Store))
			t.truthy((parts.fashion or 0) > 0, "moda sem custo")
			t.truthy((parts.jewelry or 0) > 0, "joalheria sem custo")
			local shop = {
				crew = {
					cashier = { { w = 6 }, { w = 6 } },
					boxoffice = { { w = 5 } },
				},
			}
			local pay =
				StaffLogic.salaryByBusiness(shop, Store.STAFF_BUSINESS, Products.BUSINESS_ID)
			t.eq(pay[Products.BUSINESS_ID], 12)
			t.eq(pay.cinema, 5)
		end)

		t.it("hortifrúti estraga 10% a cada 10 min; mercearia não", function()
			local shop = newShop()
			shop.shelves = { a = { p = "bananas", u = 40 }, b = { p = "pasta", u = 40 } }
			t.eq(#ShopLogic.spoil(shop, 0, Products, Store), 0)
			t.eq(#ShopLogic.spoil(shop, 599, Products, Store), 0)
			local lost = ShopLogic.spoil(shop, 600, Products, Store)
			t.eq(#lost, 1)
			t.eq(shop.shelves.a.u, 36)
			t.eq(shop.shelves.b.u, 40)
		end)

		t.it("nota: média móvel e chegada maior com nota alta", function()
			local shop = newShop()
			ShopLogic.addRating(shop, 5, Store)
			ShopLogic.addRating(shop, 3, Store)
			t.eq(shop.rating.avg, 4)
			local good = ShopLogic.arrivalsPerMinute(shop, Store)
			shop.rating = { avg = 1, n = 10 }
			t.truthy(ShopLogic.arrivalsPerMinute(shop, Store) < good)
		end)
	end)
end
