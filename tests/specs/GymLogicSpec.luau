--!strict
local GymLogic = require("../../src/shared/Logic/GymLogic")

local function always(v: number): () -> number
	return function()
		return v
	end
end

return function(t)
	t.describe("GymLogic (academia)", function()
		t.it("lotação pelos armários: cheio, ninguém entra nem paga", function()
			local g = GymLogic.new()
			GymLogic.reconcile(g, { m1 = true }, 1)
			for _ = 1, GymLogic.LOCKER_CAP do
				t.truthy((GymLogic.enter(g, false)))
			end
			local id, price = GymLogic.enter(g, false)
			t.eq(id, nil)
			t.eq(price, 0)
			local _, plan = GymLogic.enter(GymLogic.new() :: any, true)
			t.eq(plan, 0) -- academia sem armário: ninguém entra
		end)

		t.it("um aparelho por pessoa; sai, higieniza ou deixa sujo", function()
			local g = GymLogic.new()
			GymLogic.reconcile(g, { m1 = true }, 1)
			GymLogic.enter(g, false)
			GymLogic.enter(g, true)
			GymLogic.step(g, 0.1, always(0))
			t.eq(g.members[1].phase, "training")
			t.eq(g.members[2].phase, "waiting")
			-- Primeiro sai sem higienizar: aparelho sujo, o segundo espera.
			local left, dirtied = GymLogic.step(g, GymLogic.TRAIN, always(0.99))
			t.eq(left, 1)
			t.eq(dirtied, 1)
			t.eq(g.members[1].phase, "waiting")
			t.eq(table.concat(GymLogic.dirtyMachines(g), ","), "m1")
			t.truthy(GymLogic.sanitize(g, "m1"))
			t.falsy(GymLogic.sanitize(g, "m1"))
			GymLogic.step(g, 0.1, always(0))
			t.eq(g.members[1].machine, "m1")
		end)

		t.it("aparelho removido devolve o aluno à espera", function()
			local g = GymLogic.new()
			GymLogic.reconcile(g, { m1 = true, m2 = true }, 2)
			GymLogic.enter(g, false)
			GymLogic.step(g, 0.1, always(0))
			t.eq(g.members[1].machine, "m1")
			GymLogic.reconcile(g, { m2 = true }, 2)
			t.eq(g.members[1].phase, "waiting")
			GymLogic.step(g, 0.1, always(0))
			t.eq(g.members[1].machine, "m2")
		end)
	end)
end
