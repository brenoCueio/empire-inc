--[[
	Gerente (13.3): aponta o gargalo com números conferíveis e nada quando
	a empresa está em ordem.
]]
local ManagerLogic = require("../../src/shared/Logic/ManagerLogic")
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local function layout(): { [string]: any }
	return {
		till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
		till2 = { i = "checkout", x = 4, z = 2, r = 0, t = 1 },
		s1 = { i = "shelf", x = 3, z = 3, r = 0, t = 1 },
		s2 = { i = "shelf_wide", x = 5, z = 3, r = 0, t = 1 },
		rack = { i = "pallet_rack", x = 8, z = 8, r = 0, t = 1 },
	}
end

local function shop(): any
	return {
		stock = {},
		dock = {},
		shelves = {},
		partial = {},
		staff = { cashier = 0, stocker = 0, restocker = 0, cleaner = 0 },
	}
end

local function keys(list): { [string]: any }
	local out = {}
	for _, f in list do
		out[f.key] = f.params
	end
	return out
end

return function(t)
	t.describe("Gerente (gargalos em linguagem simples)", function()
		t.it("empresa em ordem: nenhum aviso", function()
			t.eq(#ManagerLogic.analyze(shop(), layout(), Products, Store, { queue = {} }, 2), 0)
		end)

		t.it("expositores vazios com caixas guardadas pedem repositor (com números)", function()
			local s = shop()
			s.shelves = { s1 = { p = "pasta", u = 0 }, ["s2-s1"] = { p = "rice_bag", u = 0 } }
			s.stock = { pasta = 3, rice_bag = 5 }
			local found = keys(ManagerLogic.analyze(s, layout(), Products, Store, nil, 2))
			t.truthy(found["manager.needRestocker"])
			t.eq(found["manager.needRestocker"].n, 2)
			t.eq(found["manager.needRestocker"].boxes, 8)
			s.staff.restocker = 1
			t.eq(
				keys(ManagerLogic.analyze(s, layout(), Products, Store, nil, 2))["manager.needRestocker"],
				nil
			)
		end)

		t.it("doca acumulando pede estoquista; depósito cheio vem primeiro", function()
			local s = shop()
			s.dock = { pasta = 5 }
			local found = ManagerLogic.analyze(s, layout(), Products, Store, nil, 2)
			t.eq(found[1].key, "manager.needStocker")
			local cap = require("../../src/shared/Logic/StockLogic").capacity(layout(), Products)
			s.stock = { rice_bag = cap }
			found = ManagerLogic.analyze(s, layout(), Products, Store, nil, 2)
			t.eq(found[1].key, "manager.storageFull")
		end)

		t.it("fila longa com caixa sem atendente; procura sem estoque vira aviso", function()
			local s = shop()
			local sim = { queue = { 1, 2, 3, 4, 5 }, demand = { soda_can = 4, pasta = 1 } }
			local found = keys(ManagerLogic.analyze(s, layout(), Products, Store, sim, 1))
			t.eq(found["manager.queue"].n, 5)
			t.eq(found["manager.queue"].free, 1)
			t.eq(found["manager.missing"].name, "@product.soda_can")
			t.eq(found["manager.missing"].n, 4)
			s.stock.soda_can = 1 -- já tem guardado: não é falta de compra
			t.eq(
				keys(ManagerLogic.analyze(s, layout(), Products, Store, sim, 2))["manager.missing"],
				nil
			)
		end)

		t.it("clientes saindo sem comprar pelo mesmo motivo viram aviso", function()
			local sim = { queue = {}, exits = { browse = 9, slowQueue = 2, noCheckout = 4 } }
			local found = keys(ManagerLogic.analyze(shop(), layout(), Products, Store, sim, 2))
			t.eq(found["manager.exits"].n, 4)
			t.eq(found["manager.exits"].reason, "@manager.reason.noCheckout")
			sim.exits = { browse = 9, slowQueue = 2 }
			t.eq(
				keys(ManagerLogic.analyze(shop(), layout(), Products, Store, sim, 2))["manager.exits"],
				nil
			)
		end)

		t.it("textos do gerente nas duas línguas", function()
			for _, k in
				{ "needRestocker", "needStocker", "storageFull", "queue", "missing", "needCleaner" }
			do
				t.truthy(
					Strings.TABLES["pt-br"][`manager.{k}`] and Strings.TABLES.en[`manager.{k}`],
					k
				)
			end
		end)
	end)
end
