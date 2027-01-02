--!strict
--[[
	RouteJoin: emenda a saída de uma baia com a entrada de uma vaga, para o
	carro ir de uma à outra sem passar pela avenida quando as ruas se encontram
	antes. Os dois trajetos vêm da mesma malha (Logic/Parking), então o encontro
	é um ponto igual nos dois. Módulo PURO: aceita Vector3 ou { X, Y, Z }.
]]

local RouteJoin = {}

local NEAR = 0.5

local function near(a: any, b: any): boolean
	return math.abs(a.X - b.X) < NEAR and math.abs(a.Y - b.Y) < NEAR and math.abs(a.Z - b.Z) < NEAR
end

-- Quantos trechos do começo seguem reto: é o que o carro faz de ré ao sair.
-- Na primeira curva ele já fica de frente.
function RouteJoin.backing(points: { any }): number
	for i = 2, #points - 1 do
		local ax, az = points[i].X - points[i - 1].X, points[i].Z - points[i - 1].Z
		local bx, bz = points[i + 1].X - points[i].X, points[i + 1].Z - points[i].Z
		if math.abs(ax * bz - az * bx) > 1e-2 then
			return i - 1
		end
	end
	return math.max(0, #points - 1)
end

-- exit: da baia até a rua; entry: da rua até a vaga. Devolve o caminho e
-- quantos trechos do começo vão de ré.
function RouteJoin.join(exit: { any }, entry: { any }): ({ any }, number)
	local reverse = RouteJoin.backing(exit)
	local path = {}
	for i, p in exit do
		table.insert(path, p)
		if i > reverse then
			for j = #entry, 1, -1 do
				if near(p, entry[j]) then
					for k = j + 1, #entry do
						table.insert(path, entry[k])
					end
					return path, math.min(reverse, #path - 1)
				end
			end
		end
	end
	for _, p in entry do
		table.insert(path, p)
	end
	return path, reverse
end

return RouteJoin
