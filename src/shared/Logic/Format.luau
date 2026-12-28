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

-- Texto para busca: minúsculo e sem acentos ("Feijão" acha "feijao").
local ACCENTS: { [string]: string } = {
	["á"] = "a",
	["à"] = "a",
	["â"] = "a",
	["ã"] = "a",
	["é"] = "e",
	["ê"] = "e",
	["í"] = "i",
	["ó"] = "o",
	["ô"] = "o",
	["õ"] = "o",
	["ú"] = "u",
	["ç"] = "c",
	["Á"] = "a",
	["É"] = "e",
	["Ó"] = "o",
	["Ç"] = "c",
}
function Format.searchKey(text: string): string
	local lower = string.lower(text)
	for from, to in ACCENTS do
		lower = string.gsub(lower, from, to)
	end
	return lower
end

return Format
