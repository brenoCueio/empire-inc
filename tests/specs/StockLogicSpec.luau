--!strict
local Products = require("../../src/shared/Config/Products")
local Catalog = require("../../src/shared/Config/Catalog")
local Strings = require("../../src/shared/Localization/Strings")
local StockLogic = require("../../src/shared/Logic/StockLogic")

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

		t.it("formato salvo validado", function()
			t.truthy(StockLogic.isValid(StockLogic.newShop()))
			t.falsy(StockLogic.isValid({ stock = { x = -1 }, deliveries = {}, lotSeq = 0 }))
		end)
	end)
end
