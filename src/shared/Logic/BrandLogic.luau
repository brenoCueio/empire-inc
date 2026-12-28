--!strict
--[[
	BrandLogic: marca da empresa (fila 25), sem Roblox.

	Nome escolhido pelo dono (3 a 24 letras, sem quebra de linha nem
	símbolos de controle) e uma cor da paleta. O nome SÓ é salvo depois de
	passar pelo filtro de texto do Roblox (TextService, no servidor); aqui
	ficam a limpeza e as regras que não dependem do filtro.

	Salvo em profile.brand = { n = nome filtrado, c = índice da cor }.
]]

local BrandLogic = {}

BrandLogic.MIN = 3
BrandLogic.MAX = 24
-- Cores da marca (letreiro, totem, faixa da placa do terreno).
BrandLogic.COLORS = table.freeze({
	{ 255, 196, 61 }, -- dourado Empire
	{ 230, 70, 60 },
	{ 60, 140, 230 },
	{ 70, 180, 100 },
	{ 160, 90, 210 },
	{ 255, 140, 40 },
	{ 240, 240, 240 },
	{ 40, 200, 200 },
})

export type Brand = { n: string, c: number }

-- Limpa espaços e recusa o que não pode virar nome. Devolve o nome limpo
-- (ainda sem filtro) ou nil e o motivo.
function BrandLogic.clean(raw: any): (string?, string?)
	if type(raw) ~= "string" or #raw > 120 then
		return nil, "invalid"
	end
	if string.find(raw, "[%c]") then
		return nil, "invalid"
	end
	local name = string.gsub(string.gsub(raw, "^%s+", ""), "%s+$", "")
	name = string.gsub(name, "%s%s+", " ")
	local len = utf8.len(name)
	if len == nil then
		return nil, "invalid"
	end
	if len < BrandLogic.MIN or len > BrandLogic.MAX then
		return nil, "length"
	end
	return name, nil
end

function BrandLogic.color(index: any): { number }
	return BrandLogic.COLORS[if type(index) == "number" then index else 1] or BrandLogic.COLORS[1]
end

function BrandLogic.isValid(brand: any): boolean
	if type(brand) ~= "table" or type(brand.n) ~= "string" or type(brand.c) ~= "number" then
		return false
	end
	local len = utf8.len(brand.n)
	return len ~= nil
		and len >= 1
		and len <= BrandLogic.MAX
		and brand.c >= 1
		and brand.c <= #BrandLogic.COLORS
		and brand.c % 1 == 0
end

return BrandLogic
