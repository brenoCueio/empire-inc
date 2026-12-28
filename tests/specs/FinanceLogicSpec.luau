--!strict
local FinanceLogic = require("../../src/shared/Logic/FinanceLogic")

return function(t: any)
	t.describe("FinanceLogic (gráfico de finanças)", function()
		t.it("soma por faixa e guarda só as últimas", function()
			local f = { b = {} }
			FinanceLogic.record(f, 1000, 50, 0)
			FinanceLogic.record(f, 1100, 0, 20)
			t.eq(#f.b, 1)
			t.eq(f.b[1].t, 600)
			t.eq(f.b[1].r, 50)
			t.eq(f.b[1].e, 20)
			for n = 1, 40 do
				FinanceLogic.record(f, 1000 + n * 600, 1, 1)
			end
			t.eq(#f.b, FinanceLogic.KEEP)
			t.truthy(FinanceLogic.isValid(f))
		end)

		t.it("série preenche faixas vazias até agora", function()
			local f = { b = {} }
			FinanceLogic.record(f, 0, 10, 0)
			local s = FinanceLogic.series(f, 1200)
			t.eq(#s, FinanceLogic.KEEP)
			t.eq(s[#s].t, 1200)
			t.eq(s[#s - 2].r, 10)
			t.eq(s[#s].r, 0)
		end)

		t.it("recusa perfil corrompido", function()
			t.eq(FinanceLogic.isValid({ b = { { t = 0, r = -1, e = 0 } } }), false)
			t.eq(FinanceLogic.isValid({}), false)
		end)
	end)
end
