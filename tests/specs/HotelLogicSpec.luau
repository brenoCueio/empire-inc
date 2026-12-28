--!strict
local HotelLogic = require("../../src/shared/Logic/HotelLogic")

return function(t)
	t.describe("HotelLogic (quartos e chaves)", function()
		t.it("quarto reservado não vai para outro hóspede; menor quarto que cabe", function()
			local h = HotelLogic.new()
			HotelLogic.reconcile(h, { r1 = 1, r2 = 2, r4 = 4 })
			local a = HotelLogic.reserve(h, 2, 0)
			t.eq(a, "r2")
			local b = HotelLogic.reserve(h, 2, 0)
			t.eq(b, "r4") -- o de 2 já está reservado
			t.eq(HotelLogic.reserve(h, 2, 0), nil)
			local c = HotelLogic.reserve(h, 1, 0)
			t.eq(c, "r1")
			t.truthy(HotelLogic.isValid(h))
		end)

		t.it(
			"encerrar a hospedagem invalida a chave antiga; quarto fica sujo até limpar",
			function()
				local h = HotelLogic.new()
				HotelLogic.reconcile(h, { r1 = 2 })
				local pid, guest = HotelLogic.reserve(h, 2, 0)
				t.eq(HotelLogic.checkIn(h, pid :: string, 99, 1, 0), nil) -- outro hóspede
				local key, price = HotelLogic.checkIn(h, pid :: string, guest :: number, 2, 0)
				t.eq(price, 360)
				t.truthy(HotelLogic.validKey(h, "r1", key :: number))
				t.eq(HotelLogic.checkIn(h, "r1", guest :: number, 1, 1), nil) -- não cobra de novo
				local out = HotelLogic.tick(h, 2 * HotelLogic.NIGHT)
				t.eq(table.concat(out, ","), "r1")
				t.falsy(HotelLogic.validKey(h, "r1", key :: number))
				t.eq(HotelLogic.reserve(h, 1, 121), nil) -- sujo não é reservado
				t.truthy(HotelLogic.clean(h, "r1"))
				t.falsy(HotelLogic.clean(h, "r1"))
				-- Novo hóspede ganha cartão novo; o antigo continua inválido.
				local p2, g2 = HotelLogic.reserve(h, 1, 130)
				local key2 = HotelLogic.checkIn(h, p2 :: string, g2 :: number, 1, 130)
				t.truthy(key2 ~= key)
				t.falsy(HotelLogic.validKey(h, "r1", key :: number))
				t.truthy(HotelLogic.validKey(h, "r1", key2 :: number))
			end
		)

		t.it("reserva esquecida expira; quarto removido encerra a estadia", function()
			local h = HotelLogic.new()
			HotelLogic.reconcile(h, { r1 = 1, r2 = 1 })
			HotelLogic.reserve(h, 1, 0)
			HotelLogic.tick(h, HotelLogic.HOLD)
			t.eq(h.rooms.r1.status, "free")
			local pid, g = HotelLogic.reserve(h, 1, 100)
			HotelLogic.checkIn(h, pid :: string, g :: number, 3, 100)
			local ended = HotelLogic.reconcile(h, { r2 = 1 })
			t.eq(table.concat(ended, ","), "r1")
			t.eq(h.rooms.r1, nil)
		end)

		t.it("validador recusa ocupado sem chave", function()
			local h = HotelLogic.new()
			HotelLogic.reconcile(h, { r1 = 2 })
			h.rooms.r1.status = "occupied"
			h.rooms.r1.guest = 1
			t.falsy(HotelLogic.isValid(h))
			h.rooms.r1.key, h.rooms.r1.untilT = 1, 10
			t.truthy(HotelLogic.isValid(h))
		end)
	end)
end
