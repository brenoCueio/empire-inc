--!strict
local S = require("../../src/shared/Logic/ProgressionSim")

return function(t: any)
	t.describe("Progressão por estacionamento (simulador, curva proposta)", function()
		local prices = S.designPrices(S.PROFILES.free1h, { 1000, 2000, 5000 })
		t.it("capacidade: 3 pedestres, 5 por vaga, 200 com 40", function()
			t.eq(S.capacity(0), 3)
			t.eq(S.capacity(1), 5)
			t.eq(S.capacity(2), 10)
			t.eq(S.capacity(40), 200)
			t.eq(S.capacity(55), 200)
		end)
		t.it("curva: 3 primeiras fixas, nunca cai, 40 vagas", function()
			t.eq(#prices, 40)
			t.eq(prices[1], 1000)
			t.eq(prices[2], 2000)
			t.eq(prices[3], 5000)
			for n = 2, 40 do
				t.truthy(prices[n] >= prices[n - 1], `vaga {n} mais barata que a anterior`)
			end
		end)
		t.it("jogador grátis de 1 h/dia fica dentro das metas da diretriz", function()
			local d = S.run(S.PROFILES.free1h, prices, 730).spotsOnDay
			local bands = {
				{ 1, 2, 4 },
				{ 7, 5, 8 },
				{ 14, 8, 12 },
				{ 30, 12, 18 },
				{ 60, 18, 24 },
				{ 90, 24, 29 },
				{ 120, 29, 33 },
				{ 150, 33, 36 },
				{ 180, 36, 38 },
			}
			for _, b in bands do
				t.truthy(
					d[b[1]] >= b[2] and d[b[1]] <= b[3],
					`dia {b[1]}: {d[b[1]]} vagas (meta {b[2]}–{b[3]})`
				)
			end
		end)
		t.it("40ª vaga é conquista rara; multiplicador acelera sem pular etapas", function()
			local free = S.run(S.PROFILES.free1h, prices, 730)
			local boost = S.run(S.PROFILES.boost1h, prices, 730)
			t.truthy((free.dayOf[40] or 9999) >= 300, "40ª cedo demais para 1 h/dia")
			t.truthy((boost.dayOf[40] or 9999) < (free.dayOf[40] or 9999))
			t.truthy((boost.dayOf[40] or 0) >= 180, "multiplicador compra a 40ª antes de 6 meses")
		end)
	end)
end
