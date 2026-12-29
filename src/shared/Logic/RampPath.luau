--!strict
--[[
	RampPath: linha central de cada pista de uma rampa veicular. O mesmo
	traçado desenha a rampa (ItemModel) e guia os carros (Parking), então o
	carro nunca flutua nem afunda. Módulo PURO.
]]

local Ramps = if script ~= nil
	then require(game:GetService("ReplicatedStorage").Shared.Config.Ramps)
	else (require :: any)("../Config/Ramps")

local RampPath = {}

-- x, z em células dentro da área ocupada (giro 0); h de 0 (baixo) a 1 (andar
-- de cima); dx, dz = sentido de subida.
export type Sample = { x: number, z: number, h: number, dx: number, dz: number }

-- Altura (0 a 1) na distância s de uma pista de comprimento total: inclinação
-- constante no meio e transição suave nas duas pontas.
local function heightAt(s: number, total: number): number
	local e = Ramps.EASE
	local slope = 1 / (total - e)
	if s < e then
		return slope * s * s / (2 * e)
	elseif s > total - e then
		local left = total - s
		return 1 - slope * left * left / (2 * e)
	end
	return slope * (s - e / 2)
end

function RampPath.length(lane: Ramps.Lane): number
	local total = 0
	for _, seg in lane.path do
		total += if seg[1] == "line" then seg[2] else math.rad(seg[3]) * seg[2]
	end
	return total
end

function RampPath.samples(lane: Ramps.Lane): { Sample }
	local total = RampPath.length(lane)
	local x, z, heading, s = lane.x, lane.z, 0, 0 -- heading 0 = -Z, cresce para -X
	local out: { Sample } = {}
	local function push()
		table.insert(out, {
			x = x,
			z = z,
			h = heightAt(s, total),
			dx = -math.sin(heading),
			dz = -math.cos(heading),
		})
	end
	push()
	for _, seg in lane.path do
		local length = if seg[1] == "line" then seg[2] else math.rad(seg[3]) * seg[2]
		local n = math.ceil(length / Ramps.STEP)
		local x0, z0, h0, s0 = x, z, heading, s
		for i = 1, n do
			local at = length * i / n
			s = s0 + at
			if seg[1] == "line" then
				x = x0 - math.sin(h0) * at
				z = z0 - math.cos(h0) * at
			else
				local r = seg[2]
				heading = h0 + at / r
				-- Centro da curva à esquerda de quem sobe.
				local cx, cz = x0 - math.cos(h0) * r, z0 + math.sin(h0) * r
				x = cx + math.cos(heading) * r
				z = cz - math.sin(heading) * r
			end
			push()
		end
	end
	return out
end

-- Ponto do item (células, giro 0) para células da grade, com o giro r.
function RampPath.toGrid(item: any, e: any, x: number, z: number): (number, number)
	local dx, dz = x - item.w / 2, z - item.d / 2
	local r = e.r % 4
	if r == 1 then
		dx, dz = -dz, dx
	elseif r == 2 then
		dx, dz = -dx, -dz
	elseif r == 3 then
		dx, dz = dz, -dx
	end
	local w, d = item.w, item.d
	if r % 2 == 1 then
		w, d = d, w
	end
	return e.x + w / 2 + dx, e.z + d / 2 + dz
end

return RampPath
