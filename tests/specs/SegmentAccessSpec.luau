--!strict
-- Segmentos sem acesso: o objeto cercado não atende ninguém novo, quem já
-- estava em atendimento termina e nada se perde (carro, contrato, dinheiro).
local Products = require("../../src/shared/Config/Products")
local BankLogic = require("../../src/shared/Logic/BankLogic")
local CinemaLogic = require("../../src/shared/Logic/CinemaLogic")
local DealerLogic = require("../../src/shared/Logic/DealerLogic")
local GymLogic = require("../../src/shared/Logic/GymLogic")
local HotelLogic = require("../../src/shared/Logic/HotelLogic")
local MallLogic = require("../../src/shared/Logic/MallLogic")
local Parking = require("../../src/shared/Logic/Parking")
local WorkshopLogic = require("../../src/shared/Logic/WorkshopLogic")

local function zero(): number
	return 0
end

return function(t)
	t.describe("Segmentos sem acesso", function()
		t.it("hotel: quarto cercado não recebe hóspede; o hospedado fica até o fim", function()
			local h = HotelLogic.new()
			HotelLogic.reconcile(h, { r1 = 2, r2 = 2 })
			t.eq((HotelLogic.reserve(h, 2, 0, { r1 = true })), "r2")
			t.eq((HotelLogic.reserve(h, 2, 0, { r1 = true })), nil)
			local pid, guest = HotelLogic.reserve(h, 2, 0)
			t.eq(pid, "r1")
			HotelLogic.checkIn(h, "r1", guest :: number, 1, 0)
			t.eq((HotelLogic.reserve(h, 2, 1, { r1 = true })), nil)
			t.eq(h.rooms.r1.status, "occupied")
			t.eq(HotelLogic.tick(h, HotelLogic.NIGHT)[1], "r1")
		end)

		t.it("academia: quem treina termina, ninguém começa no aparelho cercado", function()
			local g = GymLogic.new()
			GymLogic.reconcile(g, { m1 = true }, 1)
			GymLogic.enter(g, false)
			GymLogic.step(g, 1, zero)
			GymLogic.enter(g, false)
			local left = GymLogic.step(g, GymLogic.TRAIN, zero, { m1 = true })
			t.eq(left, 1)
			t.eq(g.members[1].phase, "waiting")
			GymLogic.step(g, 1, zero)
			t.eq(g.members[1].machine, "m1")
		end)

		t.it("cinema: fileira cercada não vende; ingresso vendido continua valendo", function()
			local c = CinemaLogic.new({ a = 4, b = 4 })
			local s = CinemaLogic.current(c, 0)
			local sold = CinemaLogic.reserve(c, s.id, 2, 0) :: any
			t.eq(sold.row, "a")
			local off = { a = true }
			t.eq((CinemaLogic.reserve(c, s.id, 2, 0, off) :: any).row, "b")
			t.eq(CinemaLogic.free(c, s, off), 2)
			t.eq(CinemaLogic.reserve(c, s.id, 1, 0, { a = true, b = true }), nil)
			t.eq(CinemaLogic.pay(c, sold.id, 1), 2 * CinemaLogic.TICKET)
		end)

		t.it("concessionária: carro cercado fica no pátio e ninguém o escolhe", function()
			local d = DealerLogic.new()
			DealerLogic.stock(d, "v1", "sedan", 0)
			t.eq(DealerLogic.choose(d, 1e9, 1, 0, { v1 = true }), nil)
			t.truthy(d.lot.v1)
			t.eq(DealerLogic.choose(d, 1e9, 1, 0), "v1")
		end)

		t.it("oficina: box cercado termina o carro que tem e não chama outro", function()
			local shop: any = { stock = {}, partial = {} }
			local w = WorkshopLogic.new()
			WorkshopLogic.accept(w, shop, "wash", Products)
			WorkshopLogic.step(w, shop, { "b1" }, 1, Products)
			local second = WorkshopLogic.accept(w, shop, "wash", Products) :: string
			local off = { b1 = true }
			t.eq(#WorkshopLogic.step(w, shop, { "b1" }, 100, Products, nil, off), 1)
			WorkshopLogic.step(w, shop, { "b1" }, 1, Products, nil, off)
			t.eq(w.orders[second].status, "queued")
			WorkshopLogic.step(w, shop, { "b1" }, 1, Products)
			t.eq(w.orders[second].status, "bay")
		end)

		t.it("banco: guichê cercado termina a senha atual; carro-forte pula o terminal", function()
			local q = BankLogic.newQueue()
			local first = BankLogic.takeTicket(q, true, 100, 0)
			BankLogic.queueStep(q, 1, 1)
			local second = BankLogic.takeTicket(q, true, 100, 0)
			local r = BankLogic.queueStep(q, 1, BankLogic.TELLER_SECONDS, 0)
			t.eq(r.done[1], first)
			t.eq(#r.left, 0)
			t.eq(#r.called, 0)
			t.eq(BankLogic.queueStep(q, 1, 1, 1).called[1].ticket, second)
			local bank = BankLogic.new()
			BankLogic.reconcile(bank, { a1 = true })
			BankLogic.deposit(bank, 1000)
			t.eq(#BankLogic.transportPlan(bank, { a1 = true }), 0)
			t.eq(#BankLogic.transportPlan(bank), 1)
			t.truthy(BankLogic.balanced(bank))
		end)

		t.it("shopping: unidade cercada mantém o contrato, sem aluguel no período", function()
			local mall = MallLogic.new()
			MallLogic.sign(mall, "u1", MallLogic.offers(mall, "u1", 16)[1], 0)
			local units = { u1 = true }
			local pay, sales, ended = MallLogic.tick(mall, units, 1, 60, 1, 1, { u1 = true })
			t.eq(pay, 0)
			t.eq(sales, 0)
			t.eq(#ended, 0)
			t.truthy(mall.contracts.u1)
			t.truthy((MallLogic.tick(mall, units, 1, 60, 1, 1)) > 0)
		end)
	end)

	t.describe("Saída da vaga", function()
		local function p(x: number, z: number)
			return { x = x, z = z, f = 0 }
		end
		t.it("sai de ré só até a primeira curva", function()
			t.eq(Parking.backing({ p(0, 0), p(0, -2), p(0, -4), p(1, -4), p(9, -4) }), 2)
			t.eq(Parking.backing({ p(0, 0), p(0, -2), p(3, -2) }), 1)
			t.eq(Parking.backing({ p(0, 0), p(0, -2), p(0, -4) }), 2)
			t.eq(Parking.backing({ p(0, 0) }), 0)
		end)
	end)
end
