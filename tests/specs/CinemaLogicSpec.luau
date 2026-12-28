--!strict
local CinemaLogic = require("../../src/shared/Logic/CinemaLogic")

return function(t)
	t.describe("CinemaLogic (sessões e ingressos)", function()
		t.it("dois grupos disputam a última fileira: só um reserva", function()
			local c = CinemaLogic.new({ a = 6, b = 6 })
			local s = CinemaLogic.current(c, 0)
			local g1 = CinemaLogic.reserve(c, s.id, 6, 1)
			t.truthy(g1)
			t.eq(g1.row, "a")
			local g2 = CinemaLogic.reserve(c, s.id, 4, 1)
			t.eq(g2.row, "b")
			-- Sobram 2 cadeiras na fileira b: grupo de 4 não cabe junto.
			t.eq(CinemaLogic.reserve(c, s.id, 4, 2), nil)
			local g3 = CinemaLogic.reserve(c, s.id, 2, 2)
			t.truthy(g3)
			t.eq(g3.from, 5)
			t.eq(CinemaLogic.free(c, s), 0)
			t.eq(CinemaLogic.reserve(c, s.id, 1, 3), nil)
		end)

		t.it("sessão em exibição é achada (espectadores), não só a que vende", function()
			local c = CinemaLogic.new({ a = 6 })
			local s = CinemaLogic.current(c, 0)
			local g = CinemaLogic.reserve(c, s.id, 6, 0) :: any
			CinemaLogic.pay(c, g.id, 1)
			t.eq(CinemaLogic.showing(c), nil)
			CinemaLogic.tick(c, s.start + 1)
			local now = CinemaLogic.showing(c)
			t.truthy(now and now.id == s.id, "a sessão paga está em exibição")
			local selling = CinemaLogic.current(c, s.start + 1)
			t.truthy(selling.id ~= s.id, "current devolve outra sessão (à venda)")
		end)

		t.it("reserva sem pagamento expira e libera as cadeiras", function()
			local c = CinemaLogic.new({ a = 4 })
			local s = CinemaLogic.current(c, 0)
			local g = CinemaLogic.reserve(c, s.id, 4, 0) :: any
			CinemaLogic.tick(c, CinemaLogic.HOLD_TTL + 1)
			t.eq(c.tickets[g.id].status, "expired")
			t.eq(CinemaLogic.pay(c, g.id, CinemaLogic.HOLD_TTL + 1), nil)
			t.eq(CinemaLogic.free(c, s), 4)
			t.truthy(CinemaLogic.reserve(c, s.id, 4, CinemaLogic.HOLD_TTL + 2))
		end)

		t.it("reembolso coerente: antes do início devolve o pago, depois nada", function()
			local c = CinemaLogic.new({ a = 6 })
			local s = CinemaLogic.current(c, 0)
			local g = CinemaLogic.reserve(c, s.id, 3, 0) :: any
			t.eq(CinemaLogic.pay(c, g.id, 5), 3 * CinemaLogic.TICKET)
			t.eq(CinemaLogic.pay(c, g.id, 6), nil) -- não paga duas vezes
			t.eq(CinemaLogic.cancel(c, g.id, 10), 3 * CinemaLogic.TICKET)
			t.eq(CinemaLogic.cancel(c, g.id, 11), nil) -- nem reembolsa duas
			t.eq(CinemaLogic.free(c, s), 6)
			local h = CinemaLogic.reserve(c, s.id, 2, 12) :: any
			CinemaLogic.pay(c, h.id, 13)
			CinemaLogic.tick(c, s.start)
			t.eq(CinemaLogic.cancel(c, h.id, s.start + 1), 0)
		end)

		t.it("ingresso entra uma vez; sessão exibe, limpa e abre a próxima", function()
			local c = CinemaLogic.new({ a = 6 })
			local s = CinemaLogic.current(c, 0)
			local g = CinemaLogic.reserve(c, s.id, 2, 0) :: any
			CinemaLogic.pay(c, g.id, 1)
			t.falsy(CinemaLogic.admit(c, g.id, 1)) -- cedo demais
			t.truthy(CinemaLogic.admit(c, g.id, s.start - 10))
			t.falsy(CinemaLogic.admit(c, g.id, s.start - 9))
			local kinds = {}
			for now = s.start, s.ends + CinemaLogic.CLEAN + 1 do
				for _, e in CinemaLogic.tick(c, now) do
					table.insert(kinds, e.kind)
				end
			end
			t.eq(table.concat(kinds, ","), "start,end,clean")
			local nxt = CinemaLogic.current(c, s.ends + CinemaLogic.CLEAN + 2)
			t.eq(nxt.id, 2)
			t.truthy(nxt.start > s.ends)
		end)

		t.it("próxima sessão à venda respeita exibição e limpeza da atual", function()
			local c = CinemaLogic.new({ a = 6 })
			local s = CinemaLogic.current(c, 0)
			CinemaLogic.tick(c, s.start)
			local nxt = CinemaLogic.current(c, s.start + 1)
			t.truthy(nxt.start >= s.ends + CinemaLogic.CLEAN)
			t.eq(CinemaLogic.current(c, s.start + 2).id, nxt.id)
		end)
	end)
end
