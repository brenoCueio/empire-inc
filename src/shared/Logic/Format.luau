--!strict
--[[
	Format: números para exibição, de acordo com o idioma.
	pt-br: 1.234.567 | en: 1,234,567
	Dinheiro: pt-br $1.986.324,00 | en $1,986,324.00
	Módulo PURO (testado com Lune).
]]

local Format = {}

function Format.integer(n: number, locale: string?): string
	local separator = if locale == "pt-br" then "." else ","
	local negative = n < 0
	local digits = tostring(math.floor(math.abs(n)))
	local parts = {}
	local len = #digits
	local first = len % 3
	if first > 0 then
		table.insert(parts, string.sub(digits, 1, first))
	end
	for i = first + 1, len, 3 do
		table.insert(parts, string.sub(digits, i, i + 2))
	end
	local text = table.concat(parts, separator)
	return if negative then "-" .. text else text
end

-- Valores do jogo são inteiros; os centavos aparecem sempre como ,00 / .00.
function Format.money(n: number, locale: string?): string
	local decimal = if locale == "pt-br" then "," else "."
	local text = Format.integer(math.abs(n), locale)
	return (if n < 0 then "-$" else "$") .. text .. decimal .. "00"
end

return Format
