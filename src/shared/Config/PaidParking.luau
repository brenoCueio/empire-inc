--!strict
--[[
	PaidParking: estacionamento pago (diretriz de 2027-01-01, "Estacionamento
	comercial"). Regras em Logic/ParkingFee, dinheiro em PaidParkingService.
	O preço é tabelado; o dono escolhe só quem paga.
]]

local PaidParking = {}

PaidParking.BUSINESS = "parking"

-- Quem paga. "free" é o começo: nada muda para quem já tinha parquímetros.
PaidParking.MODES = table.freeze({ "free", "buyers", "all" }) :: { string }
PaidParking.DEFAULT = "free"

-- Equipamento de cobrança -> quantos carros ele atende ao mesmo tempo.
PaidParking.METERS = table.freeze({ parking_meter = 5, parking_kiosk = 40 }) :: { [string]: number }
PaidParking.GATES = table.freeze({ parking_gate = true }) :: { [string]: boolean }

-- Tarifa por permanência: entrada mais cada minuto começado, com teto.
PaidParking.BASE = 4
PaidParking.PER_MINUTE = 2
PaidParking.MAX = 20

-- Parte do movimento que se perde por cobrar (0,08 = 8% menos clientes).
PaidParking.DEMAND_LOSS =
	table.freeze({ free = 0, buyers = 0.03, all = 0.08 }) :: { [string]: number }

-- As cobranças entram no livro-caixa juntas, de tempos em tempos.
PaidParking.FLUSH_SECONDS = 10

return PaidParking
