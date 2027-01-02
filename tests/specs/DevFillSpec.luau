--[[
	Botão Dev de abastecer os expositores já colocados: cada móvel recebe um
	produto que aceita, cheio, e nada é montado.
]]
local DevFill = require("../../src/shared/Logic/DevFill")
local Products = require("../../src/shared/Config/Products")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local Store = require("../../src/shared/Config/Store")

return function(t)
	t.describe("DevFill (abastecer móveis colocados)", function()
		t.it("todo expositor do jogo sai cheio, com produto que ele aceita", function()
			local layout, n = {}, 0
			for id in Store.DISPLAYS do
				n += 1
				layout[`p{n}`] = { i = id, x = n * 4, z = 0, f = 0, r = 0 }
			end
			local shop = { shelves = {}, stock = {} }
			local pieces = DevFill.shelves(shop, layout, 1, Products, Store)
			local list = ShopLogic.displays(layout, Store)
			t.eq(pieces, #list)
			for _, d in list do
				local s = shop.shelves[d.pid]
				t.truthy(s ~= nil, `{d.pid} vazio`)
				t.eq(s.u, d.units)
				local p = Products.get(s.p)
				t.truthy(ShopLogic.accepts(d.kind, p, Store), `{s.p} em {d.kind}`)
				local want = DevFill.CATEGORY[ShopLogic.entryOf(layout, d.pid).i]
				t.truthy(want == nil or p.category == want, `{s.p} não combina com a peça`)
				t.truthy((shop.stock[s.p] or 0) > 0, "sem reposição no depósito")
			end
			-- Segunda vez: já está cheio, nada muda.
			local again, units = DevFill.shelves(shop, layout, 1, Products, Store)
			t.eq(again, 0)
			t.eq(units, 0)
		end)
		t.it("respeita o produto já exposto e o fixado pelo dono", function()
			local layout = {
				a = { i = "shelf", x = 0, z = 0, f = 0, r = 0 },
				b = { i = "shelf", x = 4, z = 0, f = 0, r = 0 },
			}
			local shop = {
				shelves = { a = { p = "pasta", u = 3 } },
				stock = {},
				assign = { b = "cookies" },
			}
			DevFill.shelves(shop, layout, 1, Products, Store)
			t.eq(shop.shelves.a.p, "pasta")
			t.eq(shop.shelves.b.p, "cookies")
		end)
		t.it("toda peça com categoria própria existe", function()
			for id in DevFill.CATEGORY do
				t.truthy(Store.DISPLAYS[id] ~= nil, id)
			end
		end)
	end)
end
