--!strict
local MallLogic = require("../../src/shared/Logic/MallLogic")

return function(t)
	t.describe("MallLogic (shopping e aluguel)", function()
		t.it("sala de escritório recebe só empresa; loja recebe só lojista", function()
			local office = {}
			for _, tenant in MallLogic.OFFICE_TENANTS do
				office[tenant.key] = true
			end
			for _, tenant in MallLogic.TENANTS do
				t.falsy(office[tenant.key], tenant.key)
			end
			local mall = MallLogic.new()
			for n = 1, #MallLogic.OFFICE_TENANTS do
				local offer = MallLogic.offers(mall, `o{n}`, 9, 0.5, true)[1]
				t.truthy(office[offer.tenant], offer.tenant)
				t.truthy(MallLogic.sign(mall, `o{n}`, offer, 0), offer.tenant)
			end
			t.eq(MallLogic.offers(mall, "x", 9, 0.5, true)[1], nil)
			t.falsy(office[MallLogic.offers(mall, "y", 9, 0.5)[1].tenant])
		end)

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

		t.it(
			"áreas comuns: exigência cresce com as unidades e conforto mede o que falta",
			function()
				local empty = MallLogic.common({}, 0)
				t.eq(empty.comfort, 1)
				t.eq(#empty.missing, 0)
				local one = MallLogic.common({}, 1)
				-- 1 unidade: 1 banco, 1 lixeira, 1 planta; nada mais.
				t.eq(one.comfort, 0)
				t.eq(table.concat(one.missing, ","), "seat,bin,green")
				local four = MallLogic.common({ seat = 2, bin = 2, green = 1, info = 1 }, 4)
				-- 4 unidades: seat 2/2, bin 2/2, green 1/2, restroom 0/1, info 1/1, water 0/1.
				t.truthy(math.abs(four.comfort - 3.5 / 6) < 1e-9, tostring(four.comfort))
				t.eq(table.concat(four.missing, ","), "green,restroom,water")
				-- Manutenção: lixeira 1, planta 1, totem 1 por minuto; banco 0.
				t.eq(four.upkeep, 2 + 1 + 1)
				local full = MallLogic.common(
					{ seat = 9, bin = 9, green = 9, restroom = 1, info = 1, water = 1 },
					6
				)
				t.eq(full.comfort, 1)
				t.eq(#full.missing, 0)
			end
		)

		t.it(
			"conforto muda aluguel pedido e vendas do lojista, nunca o faturamento ao dono",
			function()
				local low = MallLogic.offers(MallLogic.new(), "u1", 9, 0)[1]
				local mid = MallLogic.offers(MallLogic.new(), "u1", 9, nil)[1]
				local high = MallLogic.offers(MallLogic.new(), "u1", 9, 1)[1]
				t.eq(mid.rent, 9 * MallLogic.RENT_PER_CELL)
				t.truthy(
					low.rent < mid.rent and mid.rent < high.rent,
					`{low.rent} {mid.rent} {high.rent}`
				)
				local function run(comfort: number?)
					local mall = MallLogic.new()
					MallLogic.sign(mall, "u1", mid, 0)
					local pay, sales = 0, 0
					for _ = 1, 600 do
						local p, sv = MallLogic.tick(mall, { u1 = true }, 0.5, 1, 10, comfort)
						pay += p
						sales += sv
					end
					return pay, sales
				end
				local payLow, salesLow = run(0)
				local payHigh, salesHigh = run(1)
				t.truthy(salesHigh > salesLow * 1.4, `{salesLow} {salesHigh}`)
				t.truthy(payHigh > payLow, `{payLow} {payHigh}`)
				-- Dono recebe aluguel + participação, bem menos que o faturamento.
				t.truthy(payHigh < salesHigh * 0.5, `{payHigh} {salesHigh}`)
			end
		)
	end)
end
