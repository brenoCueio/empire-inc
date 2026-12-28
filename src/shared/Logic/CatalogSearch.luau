--!strict
--[[
	CatalogSearch: busca do catálogo do Construir, sem Roblox.

	Sem acento e sem maiúscula (inclusive letras acentuadas maiúsculas, que
	string.lower não converte em UTF-8), e por palavras: "fogueira patio"
	acha "Fogueira de pátio". Espaços nas pontas são ignorados.
]]

local CatalogSearch = {}

local FOLD: { [string]: string } = {
	["á"] = "a",
	["à"] = "a",
	["â"] = "a",
	["ã"] = "a",
	["ä"] = "a",
	["é"] = "e",
	["è"] = "e",
	["ê"] = "e",
	["ë"] = "e",
	["í"] = "i",
	["ì"] = "i",
	["î"] = "i",
	["ï"] = "i",
	["ó"] = "o",
	["ò"] = "o",
	["ô"] = "o",
	["õ"] = "o",
	["ö"] = "o",
	["ú"] = "u",
	["ù"] = "u",
	["û"] = "u",
	["ü"] = "u",
	["ç"] = "c",
	["ñ"] = "n",
	["Á"] = "a",
	["À"] = "a",
	["Â"] = "a",
	["Ã"] = "a",
	["É"] = "e",
	["Ê"] = "e",
	["Í"] = "i",
	["Ó"] = "o",
	["Ô"] = "o",
	["Õ"] = "o",
	["Ú"] = "u",
	["Ü"] = "u",
	["Ç"] = "c",
}

function CatalogSearch.normalize(text: string): string
	local out = string.lower(text)
	for from, to in FOLD do
		out = string.gsub(out, from, to)
	end
	out = string.gsub(out, "[_%-%.,;:/]", " ")
	return out
end

-- Todas as palavras da busca aparecem no texto (em qualquer ordem).
function CatalogSearch.matches(query: string, haystack: string): boolean
	local hay = CatalogSearch.normalize(haystack)
	local any = false
	for word in string.gmatch(CatalogSearch.normalize(query), "%S+") do
		any = true
		if not string.find(hay, word, 1, true) then
			return false
		end
	end
	return any
end

return CatalogSearch
