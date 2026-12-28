--!strict
local MallLogic = require("../../src/shared/Logic/MallLogic")

return function(t)
	t.describe("MallLogic (shopping e aluguel)", function()
		t.it("dono recebe aluguel + participação, nunca o faturamento inteiro", function()
			local mall = MallLogic.new()
			local offer = MallLogic.offers(mall, "u1", 16)[1]
			t.truthy(offer)
			t.truthy((MallLogic.sign(mall, "u1", offer, 0)))
			local pay, sales = 0, 0
			for _ = 1, 600 do
				local p, s = MallLogic.tick(mall, { u1 = true }, 0.5, 1, 100)
				pay += p
				sales += s
			end
			-- 10 minutos: aluguel 32/min e participação sobre as vendas.
			local expected = 16 * MallLogic.RENT_PER_CELL * 10 + sales * offer.shareBp / 10000
			-- O que sobra em `acc` (menos de $1) fica para o próximo minuto.
			t.truthy(math.abs(pay - expected) < 1.5, `{pay} vs {expected}`)
			t.truthy(pay < sales, "dono recebe menos que o faturamento do lojista")
		end)

		t.it("renomear muda o diretório; encerrar tira a loja e o aluguel (A17)", function()
			local mall = MallLogic.new()
			MallLogic.sign(mall, "u1", MallLogic.offers(mall, "u1", 9)[1], 0)
			MallLogic.sign(mall, "u2", MallLogic.offers(mall, "u2", 9)[1], 0)
			t.eq(#MallLogic.directory(mall), 2)
			t.truthy(MallLogic.rename(mall, "u1", "Zeta Store"))
			t.falsy(MallLogic.rename(mall, "u1", "x"))
			local names = {}
			for _, d in MallLogic.directory(mall) do
				names[d.pid] = d.name
			end
			t.eq(names.u1, "Zeta Store")
			t.truthy(MallLogic.close(mall, "u1"))
			t.eq(#MallLogic.directory(mall), 1)
			local pay = 0
			for _ = 1, 120 do
				pay += (MallLogic.tick(mall, { u1 = true, u2 = true }, 0, 1, 10))
			end
			t.truthy(pay > 0)
			t.eq(mall.contracts.u1, nil)
		end)

		t.it(
			"contrato vence no prazo e unidade removida encerra; lojista não aluga duas",
			function()
				local mall = MallLogic.new()
				local offer = MallLogic.offers(mall, "u1", 4)[1]
				MallLogic.sign(mall, "u1", offer, 0)
				t.eq((select(2, MallLogic.sign(mall, "u2", offer, 0))), "tenant_busy")
				t.eq(
					(select(2, MallLogic.sign(mall, "u1", MallLogic.offers(mall, "u1", 4)[1], 0))),
					"occupied"
				)
				local _, _, ended =
					MallLogic.tick(mall, { u1 = true }, 0, 1, offer.minutes * 60 + 1)
				t.eq(ended[1], "u1")
				MallLogic.sign(mall, "u3", MallLogic.offers(mall, "u3", 4)[1], 0)
				local _, _, gone = MallLogic.tick(mall, {}, 0, 1, 5)
				t.eq(gone[1], "u3")
				t.truthy(MallLogic.isValid(mall))
			end
		)
	end)
end
