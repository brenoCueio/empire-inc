--!strict
--[[
	CrowdPath: trajeto de um cliente desenhado no aparelho (C2,
	docs/CROWD_SCALE_PLAN.md). Módulo PURO.

	O servidor guarda só dados: para cada trecho manda os pontos do caminho,
	a hora de início (relógio do servidor) e a velocidade. Cada aparelho
	calcula sozinho onde o boneco está, sem tráfego contínuo de posições.

	encode/decode: pontos em texto curto ("x,y,z;x,y,z", décimos de stud),
	que cabe num atributo. at(): posição e direção no instante t.
]]

local CrowdPath = {}

export type Point = { x: number, y: number, z: number }

-- Pontos demais num atributo pesam na rede; trechos longos ficam com os
-- primeiros e o último (o caminho do Roblox já vem enxuto).
CrowdPath.MAX_POINTS = 48

local function round(v: number): string
	local r = math.floor(v * 10 + 0.5) / 10
	if r == math.floor(r) then
		return string.format("%d", r)
	end
	return string.format("%.1f", r)
end

function CrowdPath.encode(points: { Point }): string
	local out = table.create(#points)
	local count = math.min(#points, CrowdPath.MAX_POINTS)
	for i = 1, count do
		local p = if i == count then points[#points] else points[i]
		out[i] = `{round(p.x)},{round(p.y)},{round(p.z)}`
	end
	return table.concat(out, ";")
end

function CrowdPath.decode(text: any): { Point }
	local list: { Point } = {}
	if type(text) ~= "string" then
		return list
	end
	for chunk in string.gmatch(text, "[^;]+") do
		local x, y, z = string.match(chunk, "^(-?[%d%.]+),(-?[%d%.]+),(-?[%d%.]+)$")
		local nx, ny, nz = tonumber(x), tonumber(y), tonumber(z)
		if nx and ny and nz then
			table.insert(list, { x = nx, y = ny, z = nz })
		end
		if #list >= CrowdPath.MAX_POINTS then
			break
		end
	end
	return list
end

-- Comprimento no plano (a subida de escada não conta como distância extra).
function CrowdPath.length(points: { Point }): number
	local total = 0
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		total += math.sqrt((b.x - a.x) ^ 2 + (b.z - a.z) ^ 2)
	end
	return total
end

-- Segundos até o fim do trecho na velocidade dada (studs/s).
function CrowdPath.duration(points: { Point }, speed: number): number
	if speed <= 0 then
		return 0
	end
	return CrowdPath.length(points) / speed
end

-- Onde o boneco está `elapsed` segundos depois do início do trecho.
-- Devolve x, y, z, a direção (dx, dz, unitária ou 0,0) e se ainda anda.
function CrowdPath.at(
	points: { Point },
	speed: number,
	elapsed: number
): (number, number, number, number, number, boolean)
	local n = #points
	if n == 0 then
		return 0, 0, 0, 0, 0, false
	end
	if n == 1 or speed <= 0 then
		local p = points[n]
		return p.x, p.y, p.z, 0, 0, false
	end
	local left = math.max(0, elapsed) * speed
	local lastDx, lastDz = 0, 0
	for i = 2, n do
		local a, b = points[i - 1], points[i]
		local dx, dz = b.x - a.x, b.z - a.z
		local seg = math.sqrt(dx * dx + dz * dz)
		if seg > 1e-3 then
			lastDx, lastDz = dx / seg, dz / seg
			if left <= seg then
				local f = left / seg
				return a.x + (b.x - a.x) * f,
					a.y + (b.y - a.y) * f,
					a.z + (b.z - a.z) * f,
					lastDx,
					lastDz,
					true
			end
			left -= seg
		end
	end
	local p = points[n]
	return p.x, p.y, p.z, lastDx, lastDz, false
end

return CrowdPath
