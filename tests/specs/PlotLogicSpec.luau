local PlotLogic = require("../../src/server/Core/PlotLogic")
local ProfileSchema = require("../../src/server/Core/ProfileSchema")

local RULES = { MAX_DEEDS = 1, FIRST_LOT_FREE = true, PRICE = { P = 15000 } }
local SLOTS = {
	{ id = "A1", district = "Centro", size = "P" },
	{ id = "A2", district = "Centro", size = "P" },
	{ id = "B1", district = "Comercial", size = "P" },
}

return function(t)
	t.describe("PlotLogic (terrenos)", function()
		t.it("primeiro terreno é gratuito", function()
			local p = ProfileSchema.default(1)
			local ok, err, price = PlotLogic.validateClaim(p, SLOTS[1], {}, RULES)
			t.truthy(ok, err)
			t.eq(price, 0)
		end)

		t.it("não compra terreno ocupado por outro jogador", function()
			local p = ProfileSchema.default(1)
			local ok, err = PlotLogic.validateClaim(p, SLOTS[1], { A1 = 999 }, RULES)
			t.falsy(ok)
			t.eq(err, "slot_taken")
		end)

		t.it("respeita o limite de escrituras", function()
			local p = ProfileSchema.default(1)
			PlotLogic.createDeed(p, "d1", SLOTS[1], 1)
			local ok, err = PlotLogic.validateClaim(p, SLOTS[2], {}, RULES)
			t.falsy(ok)
			t.eq(err, "max_deeds")
		end)

		t.it("segundo terreno cobra o preço e exige saldo", function()
			local rules = { MAX_DEEDS = 2, FIRST_LOT_FREE = true, PRICE = { P = 15000 } }
			local p = ProfileSchema.default(1)
			PlotLogic.createDeed(p, "d1", SLOTS[1], 1)
			local ok, err, price = PlotLogic.validateClaim(p, SLOTS[2], {}, rules)
			t.falsy(ok)
			t.eq(err, "insufficient_funds")
			t.eq(price, 15000)
			p.personal.cash = 20000
			t.truthy((PlotLogic.validateClaim(p, SLOTS[2], {}, rules)))
		end)

		t.it("slot inexistente é recusado", function()
			local p = ProfileSchema.default(1)
			t.eq(select(2, PlotLogic.validateClaim(p, nil, {}, RULES)), "slot_unknown")
		end)

		t.it("escritura volta para o mesmo bairro quando há vaga", function()
			t.eq(PlotLogic.assignSlot(SLOTS, { A1 = 5 }, "P", "Centro"), "A2")
		end)

		t.it("bairro cheio: usa a vaga livre mais próxima na ordem", function()
			t.eq(PlotLogic.assignSlot(SLOTS, { A1 = 5, A2 = 6 }, "P", "Centro"), "B1")
		end)

		t.it("cidade cheia: nenhuma vaga", function()
			t.eq(PlotLogic.assignSlot(SLOTS, { A1 = 1, A2 = 2, B1 = 3 }, "P", nil), nil)
		end)

		t.it("escritura criada é salva no perfil válido", function()
			local p = ProfileSchema.default(1)
			PlotLogic.createDeed(p, "d1", SLOTS[3], 42)
			t.eq(p.deeds.d1.district, "Comercial")
			t.truthy(ProfileSchema.validate(p))
		end)
	end)
end
