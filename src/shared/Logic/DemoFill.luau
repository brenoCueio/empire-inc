--!strict
--[[
	DemoFill: um terreno cheio de verdade, para medir o jogo no limite (Modo de
	teste). Dois shoppings lado a lado, as plantas de cima repetidas até o
	décimo andar e o que sobra do térreo com piso e planta.

	Só entra o que cabe pelas regras de espaço e de piso embaixo, na ordem em
	que dá para construir. Módulo PURO.
]]

local DemoFill = {}

local REPEAT_FROM = 5 -- primeiro andar sem nada na planta do shopping
local TWIN_Z = 40 -- segundo shopping, atrás do primeiro

-- `base`: planta do shopping (Config/DemoMall). Devolve até `target` peças.
-- `pause` é chamado a cada tentativa: o servidor cede o quadro ali.
function DemoFill.entries(
	base: { any },
	build: any,
	getItem: (string) -> any,
	gridN: number,
	maxFloors: number,
	target: number,
	pause: (() -> ())?
): { any }
	local out: { any } = {}
	local used: { [string]: boolean } = {}
	local tiles: { [string]: boolean } = {}
	local function put(e: any)
		if pause then
			pause()
		end
		local item = getItem(e.i)
		if #out >= target or not item then
			return
		end
		local w, d = build.footprint(item, e.r)
		if e.x < 0 or e.z < 0 or e.x + w > gridN or e.z + d > gridN then
			return
		end
		local claims = build.claims(item, e, maxFloors, 0)
		for _, c in claims do
			if used[`{c[1]}:{build.cellKey(c[2], c[3], c[4])}`] then
				return
			end
		end
		local cells = build.cells(item, e.x, e.z, e.r)
		if e.f > 0 and item.layer ~= "floor" then
			for _, c in cells do
				if not tiles[build.cellKey(c[1], c[2], e.f)] then
					return
				end
			end
		end
		for _, c in claims do
			used[`{c[1]}:{build.cellKey(c[2], c[3], c[4])}`] = true
		end
		if item.layer == "floor" then
			for _, c in cells do
				tiles[build.cellKey(c[1], c[2], e.f)] = true
			end
		end
		table.insert(out, e)
	end
	local function copy(dz: number, from: number?, to: number)
		for _, e in base do
			local item = getItem(e.i)
			local f = e.f or 0
			-- Andar repetido: sem escada nem rampa (abririam buraco no de cima).
			if item and (from == nil or (f == from and item.special == nil)) then
				put({
					i = e.i,
					x = e.x,
					z = e.z + dz,
					f = if from then to else f,
					r = e.r,
				})
			end
		end
	end
	copy(0, nil, 0)
	copy(TWIN_Z, nil, 0)
	for f = REPEAT_FROM, maxFloors - 1 do
		copy(0, 1, f)
		copy(TWIN_Z, 1, f)
	end
	for z = 0, gridN - 1 do
		for x = 0, gridN - 1 do
			if #out >= target then
				return out
			end
			put({ i = "floor_wood", x = x, z = z, f = 0, r = 0 })
			if (x + z) % 3 == 0 then
				put({ i = "plant", x = x, z = z, f = 0, r = 0 })
			end
		end
	end
	return out
end

return DemoFill
