--!strict
local ElevatorLogic = require("../../src/shared/Logic/ElevatorLogic")

local function runUntil(car, from: number, to: number, kind: string)
	local now = from
	while now < to do
		now += 0.25
		for _, e in ElevatorLogic.step(car, now) do
			if e.kind == kind then
				return e, now
			end
		end
	end
	return nil, now
end

return function(t)
	t.describe("ElevatorLogic (cabine com fila)", function()
		t.it("busca, embarca e entrega no destino uma única vez", function()
			local car = ElevatorLogic.new(0)
			t.truthy((ElevatorLogic.request(car, "ana", 0, 2, 0)))
			local board = runUntil(car, 0, 10, "board")
			t.truthy(board)
			t.eq(board.floor, 0)
			local arrive, at = runUntil(car, 0, 20, "arrive")
			t.truthy(arrive)
			t.eq(arrive.floor, 2)
			t.eq(arrive.who[1], "ana")
			t.eq(#arrive.who, 1)
			t.eq(runUntil(car, at, at + 10, "arrive"), nil)
			t.eq(car.floor, 2)
		end)

		t.it("elevador ocupado: o segundo espera a vez e depois sobe", function()
			local car = ElevatorLogic.new(0)
			ElevatorLogic.request(car, "ana", 0, 3, 0)
			ElevatorLogic.request(car, "bia", 1, 2, 0)
			t.eq(ElevatorLogic.position(car, "bia"), 2)
			local first, at = runUntil(car, 0, 20, "arrive")
			t.eq(first.who[1], "ana")
			t.eq(ElevatorLogic.position(car, "bia"), 1)
			local second = runUntil(car, at, at + 20, "arrive")
			t.truthy(second)
			t.eq(second.who[1], "bia")
			t.eq(second.floor, 2)
		end)

		t.it("mesmo andar e destino embarcam juntos; pedido repetido é recusado", function()
			local car = ElevatorLogic.new(0)
			ElevatorLogic.request(car, "ana", 0, 2, 0)
			ElevatorLogic.request(car, "bia", 0, 2, 0)
			local ok, why = ElevatorLogic.request(car, "ana", 0, 2, 0)
			t.falsy(ok)
			t.eq(why, "already")
			t.eq((select(2, ElevatorLogic.request(car, "ana", 1, 3, 0))), "already")
			local board = runUntil(car, 0, 10, "board")
			t.eq(#board.who, 2)
		end)

		t.it("quem sai da cabine é tirado e quem espera demais perde a vez", function()
			local car = ElevatorLogic.new(0)
			ElevatorLogic.request(car, "ana", 0, 4, 0)
			ElevatorLogic.request(car, "bia", 4, 0, 0)
			runUntil(car, 0, 5, "board")
			ElevatorLogic.cancel(car, "ana")
			t.eq(runUntil(car, 0, 10, "arrive"), nil)
			-- A cabine continua e atende a bia.
			local e = runUntil(car, 10, 40, "arrive")
			t.truthy(e)
			t.eq(e.who[1], "bia")
			local stuck = ElevatorLogic.new(0)
			ElevatorLogic.request(stuck, "c1", 0, 1, 0)
			ElevatorLogic.request(stuck, "c2", 0, 1, 0)
			stuck.phase = "fetch"
			stuck.untilT = math.huge -- cabine travada
			local timeout = runUntil(stuck, 0, ElevatorLogic.WAIT_MAX + 5, "timeout")
			t.truthy(timeout)
			t.eq(timeout.who, "c2")
		end)

		t.it("altura da cabine anda entre os andares", function()
			local car = ElevatorLogic.new(0)
			ElevatorLogic.request(car, "ana", 2, 0, 0)
			ElevatorLogic.step(car, 0)
			local mid = ElevatorLogic.level(car, ElevatorLogic.PER_FLOOR)
			t.truthy(mid > 0.5 and mid < 1.5, tostring(mid))
		end)
	end)
end
