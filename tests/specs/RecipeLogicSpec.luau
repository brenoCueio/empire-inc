--!strict
local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local Store = require("../../src/shared/Config/Store")

local MENU = RecipeLogic.ACAI

return function(t)
	t.describe("RecipeLogic (açaí por receita)", function()
		t.it("cardápio do balcão: desliga tamanho/adicional, nunca o último tamanho", function()
			local layout = { s1 = { i = "acai_station", x = 1, z = 1, f = 0, r = 0, t = 1 } }
			local shop: any = { station = {} }
			t.truthy(ShopLogic.setMenu(shop, layout, "s1", "acai_700", false, Store))
			t.truthy(ShopLogic.setMenu(shop, layout, "s1", "pacoca", false, Store))
			t.falsy(ShopLogic.menuOn(shop, "s1", "acai_700"))
			t.truthy(ShopLogic.menuOn(shop, "s1", "acai_300"))
			t.truthy(ShopLogic.setMenu(shop, layout, "s1", "acai_500", false, Store))
			local ok, err = ShopLogic.setMenu(shop, layout, "s1", "acai_300", false, Store)
			t.falsy(ok)
			t.eq(err, "last_size")
			local _, bad = ShopLogic.setMenu(shop, layout, "s1", "bacon", false, Store)
			t.eq(bad, "unknown_item")
			local _, notSt = ShopLogic.setMenu(shop, layout, "nope", "acai_300", false, Store)
			t.eq(notSt, "not_station")
			t.truthy(ShopLogic.isMenuValid(shop.menuOff))
			-- Religar volta ao padrão e limpa o salvo.
			for _, id in { "acai_700", "acai_500", "pacoca" } do
				ShopLogic.setMenu(shop, layout, "s1", id, true, Store)
			end
			t.eq(shop.menuOff.s1, nil)
			t.falsy(ShopLogic.isMenuValid({ s1 = { x = false } }))
		end)

		t.it("500 ml usa 350 de açaí e 100 de creme; adicionais em gramas com limite", function()
			local stock = { acai = 1000, cream = 300, cup_500 = 2, granola = 100 }
			local r =
				RecipeLogic.assemble(stock, MENU, { size = "acai_500", extras = { granola = 30 } })
			t.truthy(r)
			t.eq(stock.acai, 650)
			t.eq(stock.cream, 200)
			t.eq(stock.granola, 70)
			t.eq(stock.cup_500, 1)
			t.eq(r.price, 22 + 3)
			t.truthy(r.margin > 0 and r.cost > 0)
			local _, why =
				RecipeLogic.assemble(stock, MENU, { size = "acai_500", extras = { granola = 70 } })
			t.eq(why, "too_much")
			t.eq(stock.acai, 650, "recusa não baixa nada")
		end)

		t.it(
			"duas estações e a última porção: só uma monta, a outra ganha alternativa",
			function()
				local stock = { acai = 600, cream = 160, cup_500 = 2, cup_300 = 2 }
				local a = RecipeLogic.assemble(stock, MENU, { size = "acai_500" })
				local b, why, alt = RecipeLogic.assemble(stock, MENU, { size = "acai_500" })
				t.truthy(a)
				t.eq(b, nil)
				t.eq(why, "no_acai")
				t.eq(alt, "acai_300")
			end
		)

		t.it("sem o copo certo, avisa antes de pagar; tirar o creme não consome creme", function()
			local stock = { acai = 2000, cream = 0, cup_300 = 1 }
			local ok, why = RecipeLogic.check(stock, MENU, { size = "acai_500" })
			t.falsy(ok)
			t.eq(why, "no_cup")
			local r =
				RecipeLogic.assemble(stock, MENU, { size = "acai_300", remove = { cream = true } })
			t.truthy(r)
			t.eq(stock.cream, 0)
			t.eq(
				(select(2, RecipeLogic.needs(MENU, { size = "acai_300", extras = { ouro = 5 } }))),
				"bad_extra"
			)
		end)
	end)
end
