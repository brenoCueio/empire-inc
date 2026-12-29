--!strict
local Products = require("../../src/shared/Config/Products")
local Catalog = require("../../src/shared/Config/Catalog")
local Strings = require("../../src/shared/Localization/Strings")
local StockLogic = require("../../src/shared/Logic/StockLogic")
local ProductLots = require("../../src/shared/Config/ProductLots")
local Store = require("../../src/shared/Config/Store")
local SizeLabels = require("../../src/shared/Config/SizeLabels")

local function layout(items: { string }): { [string]: any }
	local l = {}
	for n, id in items do
		l[`p{n}`] = { i = id, x = 40 + n, z = 1, f = 0, r = 0, t = 1 }
	end
	return l
end

return function(t)
	t.describe("Products (catálogo de mercadorias)", function()
		t.it("ids únicos, números inteiros positivos e margem entre 20% e 45%", function()
			local seen = {}
			for _, p in Products.LIST do
				t.falsy(seen[p.id], `repetido {p.id}`)
				seen[p.id] = true
				t.truthy(p.unitsPerBox >= 1 and math.floor(p.unitsPerBox) == p.unitsPerBox, p.id)
				t.truthy(p.boxCost >= 1 and math.floor(p.boxCost) == p.boxCost, p.id)
				local revenue = p.refPrice * p.unitsPerBox
				local margin = (revenue - p.boxCost) / revenue
				t.truthy(margin >= 0.2 and margin <= 0.45, `margem de {p.id}: {margin}`)
				t.truthy(table.find(Products.CATEGORIES, p.category) ~= nil, p.id)
			end
		end)

		t.it("nome e descrição em pt-br e en para cada produto e categoria", function()
			for _, locale in { "pt-br", "en" } do
				for _, p in Products.LIST do
					t.truthy(Strings.TABLES[locale][`product.{p.id}`], `{locale} product.{p.id}`)
				end
				for _, c in Products.CATEGORIES do
					t.truthy(Strings.TABLES[locale][`product.cat.{c}`], `{locale} cat {c}`)
				end
			end
		end)

		t.it("cada doca extra acelera a entrega (até metade do tempo)", function()
			local one = { d1 = { i = "dock_door" } }
			local three =
				{ d1 = { i = "dock_door" }, d2 = { i = "dock_door" }, d3 = { i = "loading_dock" } }
			local many = {}
			for n = 1, 9 do
				many[`d{n}`] = { i = "dock_door" }
			end
			t.eq(StockLogic.deliverySeconds(one, Products), Products.DELIVERY_SECONDS)
			t.eq(
				StockLogic.deliverySeconds(three, Products),
				math.floor(Products.DELIVERY_SECONDS * 0.7 + 0.5)
			)
			t.eq(StockLogic.deliverySeconds(many, Products), Products.DELIVERY_SECONDS // 2)
			local shop = StockLogic.newShop()
			StockLogic.placeOrder(shop, "pasta", 1, 10, 1000, Products, 120)
			t.eq(shop.deliveries.L1.due, 1120)
		end)

		t.it("validador de lotes aprova todos os SKUs e aponta lote com erro", function()
			local displays = {}
			for _, kinds in Store.ACCEPTS do
				for k in kinds do
					displays[k] = true
				end
			end
			local cfg = {
				categories = Products.CATEGORIES,
				displays = displays,
				segments = Products.SEGMENTS,
			}
			local problems = ProductLots.validate(Products.LIST, cfg)
			t.eq(#problems, 0, table.concat(problems, "; "))
			local skus = #ProductLots.expand()
			print(`    SKUs: {#Products.LIST} no total, {skus} gerados em lotes`)
			t.truthy(skus >= 140, tostring(skus))
			local bad = ProductLots.validate({
				{
					id = "x",
					category = "drinks",
					display = "fridge",
					icon = "a",
					unitsPerBox = 10,
					boxCost = 1,
					refPrice = 5,
				},
				{
					id = "x",
					category = "nope",
					display = "nope",
					icon = "",
					unitsPerBox = 0,
					boxCost = 1,
					refPrice = 1,
				},
			}, cfg)
			t.truthy(#bad >= 5, table.concat(bad, "; "))
		end)

		t.it("itens de armazenamento e doca existem no catálogo de construção", function()
			t.truthy(Catalog.get(Products.DOCK_ITEM))
			for id in Products.STORAGE do
				t.truthy(Catalog.get(id), id)
			end
		end)
	end)

	t.describe("StockLogic (depósito e pedidos)", function()
		t.it("capacidade soma porta-paletes e paletes; doca detectada", function()
			local cap, dock =
				StockLogic.capacity(layout({ "pallet_rack", "pallet", "wall" }), Products)
			t.eq(cap, 30)
			t.falsy(dock)
			local _, dock2 = StockLogic.capacity(layout({ "loading_dock" }), Products)
			t.truthy(dock2)
		end)

		t.it("custo com entrega do fornecedor: +15% arredondado para cima", function()
			local soda = Products.get("soda_can")
			t.eq(StockLogic.orderCost(soda, 1, Products), 58) -- 50 * 1,15 = 57,5
			t.eq(StockLogic.orderCost(soda, 2, Products), 115)
		end)

		t.it("recusa pedido sem doca, sem depósito, sem espaço ou sem dinheiro", function()
			local shop = StockLogic.newShop()
			local function try(l, boxes, cash)
				local ok, err =
					StockLogic.validateOrder(shop, l, "soda_can", boxes, 1, cash, Products)
				return ok, err
			end
			t.eq(select(2, try(layout({ "pallet_rack" }), 1, 1e6)), "no_dock")
			t.eq(select(2, try(layout({ "loading_dock" }), 1, 1e6)), "no_storage")
			local full = layout({ "loading_dock", "pallet" })
			t.eq(select(2, try(full, 7, 1e6)), "no_space")
			t.eq(select(2, try(full, 1, 10)), "no_funds")
			t.eq(select(2, try(full, 0, 1e6)), "invalid_boxes")
			t.eq(select(2, try(full, 1.5, 1e6)), "invalid_boxes")
			t.truthy(try(full, 6, 1e6))
			local ok, err = StockLogic.validateOrder(shop, full, "nao_existe", 1, 1, 1e6, Products)
			t.falsy(ok)
			t.eq(err, "unknown_product")
		end)

		t.it("lotes a caminho ocupam espaço; entrega só no vencimento e uma vez", function()
			local shop = StockLogic.newShop()
			local l = layout({ "loading_dock", "pallet" })
			local lot = StockLogic.placeOrder(shop, "soda_can", 4, 230, 100, Products)
			t.eq(lot, "L1")
			local ok, err = StockLogic.validateOrder(shop, l, "pasta", 3, 1, 1e6, Products)
			t.falsy(ok)
			t.eq(err, "no_space")
			t.eq(#StockLogic.deliverDue(shop, 100 + Products.DELIVERY_SECONDS - 1), 0)
			t.eq(StockLogic.stored(shop), 0)
			local delivered = StockLogic.deliverDue(shop, 100 + Products.DELIVERY_SECONDS)
			t.eq(#delivered, 1)
			t.eq(shop.stock.soda_can, 4)
			t.eq(#StockLogic.deliverDue(shop, 1e9), 0)
			t.eq(shop.stock.soda_can, 4)
		end)

		t.it("limite de lotes pendentes", function()
			local shop = StockLogic.newShop()
			local l = layout({ "loading_dock", "pallet_rack", "pallet_rack", "pallet_rack" })
			for _ = 1, Products.MAX_PENDING_LOTS do
				StockLogic.placeOrder(shop, "pasta", 1, 1, 0, Products)
			end
			local _, err = StockLogic.validateOrder(shop, l, "pasta", 1, 1, 1e6, Products)
			t.eq(err, "too_many_lots")
		end)

		t.it("rushAll entrega tudo no próximo passo", function()
			local shop = StockLogic.newShop()
			StockLogic.placeOrder(shop, "pasta", 2, 1, 1000, Products)
			StockLogic.rushAll(shop, 1000)
			t.eq(#StockLogic.deliverDue(shop, 1000), 1)
			t.eq(shop.stock.pasta, 2)
		end)

		t.it("visual: caixas distribuídas pelos depósitos em ordem", function()
			local a = StockLogic.allocate(
				{ { pid = "a", capacity = 24 }, { pid = "b", capacity = 6 } },
				26
			)
			t.eq(a.a, 24)
			t.eq(a.b, 2)
		end)

		t.it("12.4: endereço por rack, zonas separadas e caixa aberta junto do produto", function()
			local storages = {}
			for k = 1, 5 do
				table.insert(storages, { pid = `r{k}`, capacity = 6 })
			end
			local shop = StockLogic.newShop()
			-- soda_can é de geladeira (resfriado); pasta é seco.
			shop.stock = { soda_can = 3, pasta = 8 }
			shop.partial = { pasta = 5, rice = 4 }
			local plans = StockLogic.addresses(storages, shop, Products)
			t.eq(StockLogic.addressCode(plans.r1), "A-01-01")
			t.eq(StockLogic.addressCode(plans.r5), "A-02-01")
			-- Seco primeiro: pasta enche o rack 1 e passa ao 2 com a aberta.
			t.eq(plans.r1.slots[1].p, "pasta")
			t.eq(plans.r1.slots[1].n, 6)
			t.eq(plans.r2.slots[1].p, "pasta")
			t.eq(plans.r2.slots[1].n, 2)
			t.eq(plans.r2.slots[1].open, 5)
			-- Arroz só tem caixa aberta: ocupa uma posição.
			t.eq(plans.r2.slots[2].p, "rice")
			t.eq(plans.r2.slots[2].open, 4)
			-- Resfriado depois do seco.
			t.eq(plans.r2.slots[3].p, "soda_can")
			t.eq(StockLogic.zoneOf(Products.get("soda_can")), "cold")
			local total = 0
			for _, plan in plans do
				for _, slot in plan.slots do
					total += slot.n
				end
			end
			t.eq(total, 11)
		end)

		t.it(
			"rótulo de tamanho com palavra em português tem tradução para o inglês",
			function()
				local missing = {}
				for _, p in ProductLots.expand() do
					local lower = string.lower(p.size)
					local portuguese = false
					for _, ch in
						{ "ã", "õ", "ç", "á", "é", "í", "ó", "ú", "â", "ê", "ô", "à" }
					do
						if string.find(lower, ch, 1, true) then
							portuguese = true
						end
					end
					for _, w in
						{
							"saco",
							"caixa",
							"tubo",
							"com",
							"sem",
							"de",
							"para",
							"folhas",
							"peças",
							"un",
							"UI",
						}
					do
						if string.find(" " .. p.size .. " ", `[%s%(]{w}[%s%.%)]`) then
							portuguese = true
						end
					end
					local plainUnit = not portuguese
					if not plainUnit and SizeLabels[p.size] == nil and not missing[p.size] then
						missing[p.size] = true
						table.insert(missing :: any, p.size)
					end
				end
				t.eq(#(missing :: any), 0, `sem tradução: {table.concat(missing :: any, ", ")}`)
			end
		)

		t.it("formato salvo validado", function()
			t.truthy(StockLogic.isValid(StockLogic.newShop()))
			t.falsy(StockLogic.isValid({ stock = { x = -1 }, deliveries = {}, lotSeq = 0 }))
		end)
	end)
	t.describe("StockLogic picape (V0.3b)", function()
		local function shopWithCargo(): any
			local shop: any = StockLogic.newShop()
			shop.cargo = {}
			shop.cargoSeq = 0
			return shop
		end
		local soda = Products.get("soda_can") :: any
		local storage = layout({ Products.DOCK_ITEM, "pallet_rack" }) -- 24 caixas

		t.it("preço de tabela, sem os +15% da entrega", function()
			local ok, err, cost = StockLogic.validateLoad(
				shopWithCargo(),
				storage,
				"soda_can",
				3,
				1,
				10_000,
				12,
				Products
			)
			t.truthy(ok, err)
			t.eq(cost, soda.boxCost * 3)
			t.truthy((cost :: number) < StockLogic.orderCost(soda, 3, Products))
		end)

		t.it("recusa caçamba cheia, falta de doca, de espaço e de saldo", function()
			local shop = shopWithCargo()
			shop.cargo.soda_can = 12
			t.eq(
				select(
					2,
					StockLogic.validateLoad(shop, storage, "soda_can", 3, 1, 1e6, 12, Products)
				),
				"truck_full"
			)
			t.eq(
				select(
					2,
					StockLogic.validateLoad(
						shopWithCargo(),
						layout({ "pallet_rack" }),
						"soda_can",
						1,
						1,
						1e6,
						12,
						Products
					)
				),
				"no_dock"
			)
			local full = shopWithCargo()
			full.stock.pasta = 20
			t.eq(
				select(
					2,
					StockLogic.validateLoad(full, storage, "soda_can", 5, 1, 1e6, 12, Products)
				),
				"no_space"
			)
			t.eq(
				select(
					2,
					StockLogic.validateLoad(
						shopWithCargo(),
						storage,
						"soda_can",
						2,
						1,
						1,
						12,
						Products
					)
				),
				"no_funds"
			)
			t.eq(
				select(
					2,
					StockLogic.validateLoad(
						shopWithCargo(),
						storage,
						"soda_can",
						61,
						1,
						1e6,
						12,
						Products
					)
				),
				"invalid_boxes"
			)
			t.eq(
				select(
					2,
					StockLogic.validateLoad(
						shopWithCargo(),
						storage,
						"nope",
						1,
						1,
						1e6,
						12,
						Products
					)
				),
				"unknown_product"
			)
		end)

		t.it("carga reserva espaço também para pedidos do fornecedor", function()
			local shop = shopWithCargo()
			shop.stock.pasta = 14
			shop.cargo.soda_can = 8
			t.eq(
				select(2, StockLogic.validateOrder(shop, storage, "rice_bag", 3, 1, 1e6, Products)),
				"no_space"
			)
			t.truthy(StockLogic.validateOrder(shop, storage, "rice_bag", 2, 1, 1e6, Products))
		end)

		t.it("pedido maior que a caçamba: viagens parciais sem cobrar de novo", function()
			local shop = shopWithCargo()
			shop.cargo.pasta = 4
			t.truthy(StockLogic.validateLoad(shop, storage, "soda_can", 20, 1, 1e6, 12, Products))
			t.eq(StockLogic.loadCargo(shop, "soda_can", 20, 12, "cargo_1"), 8)
			t.eq(StockLogic.cargoBoxes(shop.cargo), 12)
			t.eq(StockLogic.pickupLeft(shop), 12)
			t.eq(StockLogic.pickupState(shop), "partial")
			-- O restante reserva espaço no depósito (24 caixas: 12 + 12).
			t.eq(StockLogic.reserved(shop), 24)
			-- Outro pedido grande espera o primeiro terminar.
			shop.cargo = {}
			t.eq(
				select(2, StockLogic.validateLoad(shop, storage, "pasta", 13, 1, 1e6, 12, Products)),
				"pickup_pending"
			)
			t.eq(StockLogic.collectPickup(shop, 12), 12)
			t.eq(shop.pickup, nil)
			t.eq(StockLogic.collectPickup(shop, 12), 0)
			t.eq(StockLogic.cargoBoxes(shop.cargo), 12)
			t.eq(
				select(
					2,
					StockLogic.validateLoad(shop, storage, "soda_can", 61, 1, 1e6, 12, Products)
				),
				"invalid_boxes"
			)
		end)

		t.it("descarga vai para a área de recebimento da doca, uma vez", function()
			local shop = shopWithCargo()
			shop.dock = {}
			StockLogic.loadCargo(shop, "soda_can", 5)
			StockLogic.loadCargo(shop, "pasta", 4)
			t.eq(StockLogic.cargoBoxes(shop.cargo), 9)
			local moved = StockLogic.unloadCargo(shop, storage, Products)
			t.eq(#moved, 2)
			t.eq(shop.dock.pasta, 4)
			t.eq(shop.dock.soda_can, 5)
			t.eq(StockLogic.cargoBoxes(shop.cargo), 0)
			t.eq(#StockLogic.unloadCargo(shop, storage, Products), 0)
		end)

		t.it("caixa física: doca -> mão -> depósito -> mão -> expositor", function()
			local shop = shopWithCargo()
			shop.dock = { soda_can = 2 }
			t.truthy(StockLogic.take(shop, "dock", "soda_can", Products))
			t.eq(shop.dock.soda_can, 1)
			t.eq(select(2, StockLogic.take(shop, "dock", "soda_can", Products)), "hands_full")
			t.eq(StockLogic.reserved(shop), 2)
			t.truthy(StockLogic.store(shop, storage, Products, Products))
			t.eq(shop.stock.soda_can, 1)
			t.eq(shop.hand, nil)
			t.eq(select(2, StockLogic.store(shop, storage, Products, Products)), "empty_hands")
			t.truthy(StockLogic.take(shop, "storage", "soda_can", Products))
			t.eq(shop.stock.soda_can, nil)
			t.eq(shop.hand.u, soda.unitsPerBox)
			t.eq(select(2, StockLogic.take(shop, "storage", "pasta", Products)), "hands_full")
			StockLogic.drop(shop, Products)
			t.eq(shop.dock.soda_can, 2)
			t.truthy(StockLogic.isHandValid(shop))
		end)

		t.it("caixa aberta volta ao depósito, sai primeiro e não duplica", function()
			local shop = shopWithCargo()
			shop.dock = {}
			shop.hand = { p = "rice_bag", u = 2 }
			t.truthy(StockLogic.store(shop, storage, Products, Products))
			t.eq(shop.partial.rice_bag, 2)
			t.eq(shop.hand, nil)
			shop.stock.rice_bag = 1
			t.truthy(StockLogic.take(shop, "storage", "rice_bag", Products))
			t.eq(shop.hand.u, 2)
			t.eq(shop.stock.rice_bag, 1)
			t.eq(shop.partial.rice_bag, nil)
			shop.hand.u = 1
			StockLogic.drop(shop, Products)
			t.eq(shop.partial.rice_bag, 1)
			t.eq(shop.dock.rice_bag, nil)
		end)

		t.it("estoquista leva uma caixa por vez e respeita o espaço", function()
			local shop = shopWithCargo()
			shop.dock = { pasta = 1, soda_can = 1 }
			t.eq(StockLogic.stockerMove(shop, storage, Products), "pasta")
			t.eq(StockLogic.stockerMove(shop, storage, Products), "soda_can")
			t.eq(StockLogic.stockerMove(shop, storage, Products), nil)
			shop.dock = { pasta = 1 }
			shop.stock.rice_bag = 22
			t.eq(StockLogic.stockerMove(shop, storage, Products), nil) -- 24 cheio
		end)

		t.it("estoquista: prioridade para peça da oficina e prateleira vazia", function()
			local shop = shopWithCargo()
			-- 20 caixas de biscoito chegaram antes; a peça vem por último no id.
			shop.dock = { cookies = 20, part_brake_pads = 1, soda_can = 1 }
			shop.shelves = { f1 = { p = "soda_can", u = 0 } }
			local urgent = { part_brake_pads = 1 }
			t.eq(StockLogic.stockerPlan(shop, storage, Products, urgent), "part_brake_pads")
			shop.dock.part_brake_pads = nil
			t.eq(StockLogic.stockerPlan(shop, storage, Products, urgent), "soda_can")
			shop.dock.soda_can = nil
			t.eq(StockLogic.stockerPlan(shop, storage, Products, urgent), "cookies")
		end)

		t.it("estoquista: plano não move; aplicação revalida a doca", function()
			local shop = shopWithCargo()
			shop.dock = { pasta = 1 }
			t.eq(StockLogic.stockerPlan(shop, storage, Products), "pasta")
			-- Caixa que outro estoquista já carrega não é planejada de novo.
			local only = shop.dock.pasta or 0
			t.truthy(
				StockLogic.stockerPlan(shop, storage, Products, nil, { pasta = only }) ~= "pasta"
			)
			t.eq(shop.dock.pasta, 1)
			shop.dock.pasta = nil -- o dono levou a caixa antes
			t.falsy(StockLogic.stockerApply(shop, storage, Products, "pasta"))
			t.eq(shop.stock.pasta, nil)
		end)

		t.it("formato da carga validado", function()
			local shop = shopWithCargo()
			shop.cargo.x = 0
			t.falsy(StockLogic.isCargoValid(shop))
		end)
	end)
end
