--!strict
local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")

local MENU = RecipeLogic.ACAI

return function(t)
	t.describe("RecipeLogic (açaí por receita)", function()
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
