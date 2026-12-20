--!strict
--[[
	TerrainBuilder: relevo da Empire City (montanhas e colinas) com o Terrain
	do Roblox, que suaviza as formas sozinho e é leve para renderizar.

	- Montanha: pilha de cilindros cada vez mais finos (rocha), com neve no topo.
	- Colina: parte de cima de uma esfera de grama.

	`terrain` e `rbx` são injetados (nos testes do Lune, um terreno simulado
	registra as chamadas).
]]

local TerrainBuilder = {}

function TerrainBuilder.build(rbx: any, terrain: any, City: any): number
	local calls = 0
	local Mat = rbx.Enum.Material
	local G = City.GROUND_Y

	for _, m in City.MOUNTAINS do
		local layers = 14
		local slice = m.height / layers
		for k = 0, layers - 1 do
			local frac = 1 - k / layers
			local radius = math.max(8, (m.size / 2) * frac)
			local y = G + k * slice + slice / 2
			local material = if k >= layers - 3
				then Mat.Snow
				elseif k >= layers - 6 then Mat.Rock
				else Mat.Ground
			if k == 0 then
				material = Mat.Grass
			end
			terrain:FillCylinder(rbx.CFrame.new(m.x, y, m.z), slice + 2, radius, material)
			calls += 1
		end
	end

	for _, h in City.HILLS do
		-- Esfera cujo topo fica `height` acima do chão e cuja base mede `size`.
		local a = h.size / 2
		local radius = (a * a + h.height * h.height) / (2 * h.height)
		local y = G + h.height - radius
		terrain:FillBall(rbx.Vector3.new(h.x, y, h.z), radius, Mat.Grass)
		calls += 1
	end
	return calls
end

return TerrainBuilder
