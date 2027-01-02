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

-- Até uma casa decimal: 8 -> "8", 7.25 -> "7,3" (pt-br) ou "7.3".
function Format.decimal(n: number, locale: string?): string
	local s = string.gsub(string.format("%.1f", n), "%.0$", "")
	return if locale == "en" then s else (string.gsub(s, "%.", ","))
end

-- Valores do jogo são inteiros; os centavos aparecem sempre como ,00 / .00.
function Format.money(n: number, locale: string?): string
	local decimal = if locale == "pt-br" then "," else "."
	local text = Format.integer(math.abs(n), locale)
	return (if n < 0 then "-$" else "$") .. text .. decimal .. "00"
end

-- Preço de UMA unidade: pode ter centavos (caixa de $50 com 12 = $4,17).
function Format.unitMoney(n: number, locale: string?): string
	local cents = math.floor(math.abs(n) * 100 + 0.5)
	local decimal = if locale == "pt-br" then "," else "."
	local text = Format.integer(cents // 100, locale)
	return `{if n < 0 and cents > 0 then "-$" else "$"}{text}{decimal}{string.format(
		"%02d",
		cents % 100
	)}`
end

-- Preço por litro: o único valor com centavos de verdade.
function Format.cents(n: number, locale: string?): string
	local total = math.floor(n * 100 + 0.5)
	local decimal = if locale == "pt-br" then "," else "."
	return `${Format.integer(total // 100, locale)}{decimal}{string.format("%02d", total % 100)}`
end

-- Valor curto para eixos e etiquetas: "$1,5 mil", "$2 mi" ("$1.5K", "$2M").
function Format.compact(n: number, locale: string?): string
	local pt = locale ~= "en"
	local size = math.abs(n)
	local unit, suffix = 1, ""
	if size >= 1e9 then
		unit, suffix = 1e9, if pt then " bi" else "B"
	elseif size >= 1e6 then
		unit, suffix = 1e6, if pt then " mi" else "M"
	elseif size >= 1e3 then
		unit, suffix = 1e3, if pt then " mil" else "K"
	end
	local text = string.gsub(string.format("%.1f", size / unit), "%.0$", "")
	if pt then
		text = string.gsub(text, "%.", ",")
	end
	return `{if n < 0 then "-" else ""}${text}{suffix}`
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
