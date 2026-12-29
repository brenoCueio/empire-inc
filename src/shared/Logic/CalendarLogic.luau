--!strict
--[[
	CalendarLogic: datas do calendário de recompensas, sem Roblox.

	Trabalha com o "número do dia" (dias inteiros desde 1970-01-01) no fuso
	único do jogo. O servidor passa o horário (os.time) e o deslocamento em
	horas; o relógio do aparelho do jogador nunca entra na conta.
	Módulo PURO.
]]

local CalendarLogic = {}

CalendarLogic.DAY = 86_400

export type Date = { y: number, m: number, d: number }

-- Número do dia no fuso do jogo.
function CalendarLogic.dayNumber(now: number, offsetHours: number): number
	return math.floor((now + offsetHours * 3600) / CalendarLogic.DAY)
end

-- Segundos até a próxima virada de dia (1 a 86.400).
function CalendarLogic.untilNext(now: number, offsetHours: number): number
	return CalendarLogic.DAY - (now + offsetHours * 3600) % CalendarLogic.DAY
end

function CalendarLogic.isLeap(y: number): boolean
	return (y % 4 == 0 and y % 100 ~= 0) or y % 400 == 0
end

local LENGTHS = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }

function CalendarLogic.daysInMonth(y: number, m: number): number
	if m == 2 and CalendarLogic.isLeap(y) then
		return 29
	end
	return LENGTHS[m]
end

-- Data civil -> número do dia (calendário gregoriano).
function CalendarLogic.fromDate(y: number, m: number, d: number): number
	local yy = if m <= 2 then y - 1 else y
	local era = yy // 400
	local yoe = yy - era * 400
	local doy = (153 * (m + (if m > 2 then -3 else 9)) + 2) // 5 + d - 1
	local doe = yoe * 365 + yoe // 4 - yoe // 100 + doy
	return era * 146_097 + doe - 719_468
end

-- Número do dia -> data civil.
function CalendarLogic.toDate(day: number): Date
	local z = day + 719_468
	local era = z // 146_097
	local doe = z - era * 146_097
	local yoe = (doe - doe // 1460 + doe // 36_524 - doe // 146_096) // 365
	local doy = doe - (365 * yoe + yoe // 4 - yoe // 100)
	local mp = (5 * doy + 2) // 153
	local d = doy - (153 * mp + 2) // 5 + 1
	local m = if mp < 10 then mp + 3 else mp - 9
	return { y = yoe + era * 400 + (if m <= 2 then 1 else 0), m = m, d = d }
end

-- Dia da semana: 0 = domingo ... 6 = sábado.
function CalendarLogic.weekday(day: number): number
	return (day + 4) % 7
end

function CalendarLogic.key(date: Date): string
	return string.format("%04d-%02d-%02d", date.y, date.m, date.d)
end

function CalendarLogic.monthKey(date: Date): string
	return string.format("%04d-%02d", date.y, date.m)
end

return CalendarLogic
