--!strict
local BankLogic = require("../../src/shared/Logic/BankLogic")

return function(t)
	t.describe("BankLogic (banco fictício)", function()
		t.it("depósito e saque mexem custódia e obrigação juntas; tarifa fica fora", function()
			local bank = BankLogic.new()
			BankLogic.reconcile(bank, { a1 = true })
			t.truthy((BankLogic.deposit(bank, 1000)))
			t.eq(bank.obligations, 1000)
			t.eq(bank.vault, 1000)
			BankLogic.refill(bank, "a1", 600)
			t.eq(bank.atms.a1.cash, 600)
			t.eq(bank.atms.a1.paper, BankLogic.ATM_PAPER_MAX)
			local id = BankLogic.beginWithdraw(bank, 200, "a1")
			t.truthy(id)
			t.truthy(BankLogic.commit(bank, id :: string))
			t.eq(bank.obligations, 800)
			t.eq(bank.atms.a1.cash, 400)
			t.truthy(BankLogic.balanced(bank))
		end)

		t.it("dois clientes tentam a última reserva: só um conclui", function()
			local bank = BankLogic.new()
			BankLogic.reconcile(bank, { a1 = true })
			BankLogic.deposit(bank, 300)
			BankLogic.refill(bank, "a1", 300)
			local first = BankLogic.beginWithdraw(bank, 300, "a1")
			local second, why = BankLogic.beginWithdraw(bank, 300, "a1")
			t.truthy(first)
			t.eq(second, nil)
			t.eq(why, "atm_empty")
			t.truthy(BankLogic.commit(bank, first :: string))
			t.eq(bank.obligations, 0)
			t.truthy(BankLogic.balanced(bank))
			-- Reabastecer com o cofre vazio não cria dinheiro.
			local moved = BankLogic.refill(bank, "a1", 500)
			t.eq(moved, 0)
			t.eq(BankLogic.atmStatus(bank, "a1").withdraw, false)
		end)

		t.it("cancelar saque na confirmação devolve uma vez só (A16)", function()
			local bank = BankLogic.new()
			BankLogic.reconcile(bank, { a1 = true })
			BankLogic.deposit(bank, 500)
			BankLogic.refill(bank, "a1", 500)
			local id = BankLogic.beginWithdraw(bank, 200, "a1") :: string
			t.eq(bank.atms.a1.cash, 300)
			t.truthy(BankLogic.cancel(bank, id))
			t.falsy(BankLogic.cancel(bank, id))
			t.falsy(BankLogic.commit(bank, id))
			t.eq(bank.atms.a1.cash, 500)
			t.eq(bank.obligations, 500)
			t.truthy(BankLogic.balanced(bank))
		end)

		t.it(
			"terminal removido devolve o numerário ao cofre; ciclos não geram dinheiro",
			function()
				local bank = BankLogic.new()
				BankLogic.reconcile(bank, { a1 = true })
				BankLogic.deposit(bank, 1000)
				BankLogic.refill(bank, "a1", 700)
				local id = BankLogic.beginWithdraw(bank, 100, "a1") :: string
				BankLogic.reconcile(bank, {})
				t.eq(bank.vault, 900)
				t.truthy(BankLogic.cancel(bank, id))
				t.eq(bank.vault, 1000)
				for _ = 1, 50 do
					BankLogic.deposit(bank, 37)
					local w = BankLogic.beginWithdraw(bank, 37) :: string
					BankLogic.commit(bank, w)
				end
				t.eq(bank.vault, 1000)
				t.eq(bank.obligations, 1000)
				t.truthy(BankLogic.isValid(bank))
				t.eq((BankLogic.beginWithdraw(bank, 2000)), nil)
				t.eq((BankLogic.deposit(bank, -5)), false)
				t.eq((BankLogic.deposit(bank, 1.5)), false)
			end
		)

		t.it("carro-forte: só terminais baixos, limitado ao cofre, custódia fecha", function()
			local bank = BankLogic.new()
			BankLogic.reconcile(bank, { a1 = true, a2 = true, a3 = true })
			bank.vault, bank.obligations = 10_000, 10_000
			bank.atms.a1.cash, bank.atms.a1.paper = 0, BankLogic.ATM_PAPER_MAX
			bank.atms.a2.cash, bank.atms.a2.paper = 15_000, BankLogic.ATM_PAPER_MAX
			bank.atms.a3.cash, bank.atms.a3.paper = 0, 5
			bank.obligations += 15_000
			local plan = BankLogic.transportPlan(bank)
			t.eq(#plan, 2) -- a2 está cheio o bastante
			t.eq(plan[1].atm, "a1")
			t.eq(plan[1].amount, 10_000) -- todo o cofre
			t.eq(plan[2].atm, "a3")
			t.eq(plan[2].amount, 0) -- cofre vazio: só o papel
			t.eq(bank.vault, 10_000) -- o plano não mexe em nada
			for _, step in plan do
				BankLogic.refill(bank, step.atm, step.amount)
			end
			t.eq(bank.vault, 0)
			t.eq(bank.atms.a3.paper, BankLogic.ATM_PAPER_MAX)
			t.truthy(BankLogic.balanced(bank))
			t.eq(#BankLogic.transportPlan(bank), 0) -- cofre vazio: viagem inútil não é planejada (nem cobrada)
		end)

		t.it("senha do guichê: ordem, um por guichê, sentado espera mais", function()
			local q = BankLogic.newQueue()
			local a = BankLogic.takeTicket(q, true, 100, 1) :: any
			local b = BankLogic.takeTicket(q, true, 200, 1) :: any
			local c = BankLogic.takeTicket(q, false, 300, 1) :: any
			t.eq(a.n, 1)
			t.eq(c.n, 3)
			t.truthy(a.seated and not b.seated, "só um lugar sentado")
			local r = BankLogic.queueStep(q, 1, 1)
			t.eq(#r.called, 1)
			t.eq(r.called[1].ticket, a) -- primeira senha primeiro
			r = BankLogic.queueStep(q, 1, BankLogic.TELLER_SECONDS)
			t.eq(#r.done, 1)
			t.eq(r.done[1], a)
			t.eq(r.called[1].ticket, b)
			BankLogic.seat(q, 1)
			t.truthy(c.seated, "quem ficou em pé senta quando vaga lugar")
			-- Sem guichê funcionando: quem espera acaba desistindo, sentado aguenta o dobro.
			local q2 = BankLogic.newQueue()
			local up = BankLogic.takeTicket(q2, true, 100, 0) :: any
			r = BankLogic.queueStep(q2, 0, BankLogic.QUEUE_PATIENCE + 1)
			t.eq(r.left[1], up)
			local sit = BankLogic.takeTicket(q2, true, 100, 1) :: any
			r = BankLogic.queueStep(q2, 0, BankLogic.QUEUE_PATIENCE + 1)
			t.eq(#r.left, 0)
			r = BankLogic.queueStep(q2, 0, BankLogic.QUEUE_PATIENCE)
			t.eq(r.left[1], sit)
			-- Fila cheia: sem senha.
			for _ = 1, BankLogic.QUEUE_MAX do
				BankLogic.takeTicket(q2, true, 1, 0)
			end
			t.eq(BankLogic.takeTicket(q2, true, 1, 0), nil)
		end)
	end)
end
