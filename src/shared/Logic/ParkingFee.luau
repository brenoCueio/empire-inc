--!strict
--[[
	ParkingFee: regras do estacionamento pago. Módulo PURO.

	Para cobrar é preciso uma cancela, um equipamento de cobrança que se possa
	alcançar a pé e ao menos uma vaga. Cada equipamento atende um número de
	carros; carro além disso para de graça.
]]

local PaidParking = if script ~= nil
	then require(script.Parent.Parent.Config.PaidParking)
	else (require :: any)("../Config/PaidParking")

local ParkingFee = {}

export type Survey = {
	spots: number,
	gates: number,
	meters: { string }, -- equipamentos em uso, em ordem
	covered: number, -- carros que eles atendem
	missing: string?, -- "spot" | "meter" | "access" | "gate"; nil = pode cobrar
}
-- t: segundos parado; bought: comprou alguma coisa.
export type Stay = { t: number, bought: boolean }

function ParkingFee.isMode(mode: any): boolean
	return type(mode) == "string" and table.find(PaidParking.MODES, mode) ~= nil
end

function ParkingFee.mode(saved: any): string
	local mode = type(saved) == "table" and saved.mode
	return if ParkingFee.isMode(mode) then mode :: any else PaidParking.DEFAULT
end

function ParkingFee.isValid(saved: any): boolean
	return saved == nil or (type(saved) == "table" and ParkingFee.isMode(saved.mode))
end

-- off: objetos sem acesso ({ [pid] = true }).
function ParkingFee.survey(
	layout: { [string]: any },
	isSpot: (string) -> boolean,
	off: { [string]: boolean }?
): Survey
	local s: Survey = { spots = 0, gates = 0, meters = {}, covered = 0 }
	local blocked = false
	for pid, e in layout do
		if type(e) ~= "table" then
			continue
		end
		local cars = PaidParking.METERS[e.i]
		if cars then
			if off and off[pid] then
				blocked = true
			else
				table.insert(s.meters, pid)
				s.covered += cars
			end
		elseif PaidParking.GATES[e.i] then
			s.gates += 1
		elseif isSpot(e.i) then
			s.spots += 1
		end
	end
	table.sort(s.meters)
	s.missing = if s.spots == 0
		then "spot"
		elseif #s.meters == 0 then (if blocked then "access" else "meter")
		elseif s.gates == 0 then "gate"
		else nil
	return s
end

function ParkingFee.fee(seconds: number): number
	local minutes = math.max(1, math.ceil(seconds / 60))
	return math.min(PaidParking.MAX, PaidParking.BASE + PaidParking.PER_MINUTE * minutes)
end

-- Valor da saída (0 = não paga).
function ParkingFee.charge(mode: string, stay: Stay): number
	if mode == "all" or (mode == "buyers" and not stay.bought) then
		return ParkingFee.fee(stay.t)
	end
	return 0
end

-- Quanto do movimento sobra com a cobrança ligada (1 = nada muda).
function ParkingFee.demand(mode: string, survey: Survey): number
	if survey.missing then
		return 1
	end
	return 1 - (PaidParking.DEMAND_LOSS[mode] or 0)
end

return ParkingFee
