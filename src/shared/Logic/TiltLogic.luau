--!strict
--[[
	TiltLogic: inclinação dos veículos dirigidos em rampas. Módulo PURO.

	O chassi é mantido em pé por um AngularVelocity. Sem correção ele subiria a
	rampa nivelado, com as rodas de trás no ar. Aqui sai a velocidade de giro
	que leva o chassi à inclinação medida no chão (frente e traseira).
]]

local TiltLogic = {}

TiltLogic.MAX_SLOPE = 0.45 -- subida por stud (cerca de 24°); acima é degrau
TiltLogic.GAIN = 6 -- 1/s
TiltLogic.MAX_RATE = 1.6 -- rad/s
TiltLogic.RAMP_SLOPE = 0.08 -- a partir daqui conta como rampa
TiltLogic.RAMP_SPEED = 22 -- studs/s

-- Inclinação (subida por stud) entre as rodas da frente e as de trás. Sem chão
-- medido em alguma ponta, devolve 0 (nivela).
function TiltLogic.slope(front: number?, rear: number?, run: number): number
	if not front or not rear or run <= 0 then
		return 0
	end
	return math.clamp((front - rear) / run, -TiltLogic.MAX_SLOPE, TiltLogic.MAX_SLOPE)
end

-- Giro (rad/s, eixos do mundo) para levar o "para cima" atual (ux, uy, uz) ao
-- da rampa. (fx, fz) = frente no plano, unitária.
function TiltLogic.rate(
	ux: number,
	uy: number,
	uz: number,
	fx: number,
	fz: number,
	slope: number
): (number, number, number)
	-- Normal do chão: perpendicular a (fx, slope, fz) e ao eixo lateral.
	local n = math.sqrt(1 + slope * slope)
	local tx, ty, tz = -fx * slope / n, 1 / n, -fz * slope / n
	-- Atual × desejado = eixo do giro, com o seno do ângulo no tamanho.
	local x, y, z = uy * tz - uz * ty, uz * tx - ux * tz, ux * ty - uy * tx
	local size = math.sqrt(x * x + y * y + z * z) * TiltLogic.GAIN
	local k = if size > TiltLogic.MAX_RATE
		then TiltLogic.GAIN * TiltLogic.MAX_RATE / size
		else TiltLogic.GAIN
	return x * k, y * k, z * k
end

-- Velocidade permitida: na rampa ninguém sobe a toda (saltaria no topo).
function TiltLogic.limit(speed: number, slope: number): number
	if math.abs(slope) < TiltLogic.RAMP_SLOPE then
		return speed
	end
	return math.clamp(speed, -TiltLogic.RAMP_SPEED, TiltLogic.RAMP_SPEED)
end

return TiltLogic
