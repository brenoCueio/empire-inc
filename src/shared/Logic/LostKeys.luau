--!strict
--[[
	LostKeys: devolve ao campo de texto as letras apertadas logo depois do
	clique. O Roblox entrega o clique e a tecla no mesmo quadro, e a tecla
	passa antes de o campo receber o teclado (reteste 0fx: a busca perdia a
	primeira letra). Módulo PURO.
]]

local LostKeys = {}

-- `pressed`: letras apertadas desde o clique, em ordem. `typed`: o que o campo
-- recebeu desde então. Só se perde o começo: se o recebido é o fim do apertado,
-- devolve o que falta na frente; em qualquer outro caso (acento, colar, apagar,
-- texto trocado por outro código), não mexe.
function LostKeys.missing(pressed: string, typed: string): string
	local lost = #pressed - #typed
	if lost <= 0 then
		return ""
	end
	if string.lower(string.sub(pressed, lost + 1)) ~= string.lower(typed) then
		return ""
	end
	return string.sub(pressed, 1, lost)
end

-- Letra ou número de um código de tecla (Enum.KeyCode segue o ASCII neles).
-- Vazio para as outras teclas e para a tecla sem código (Unknown, 0).
function LostKeys.fromCode(code: number): string
	local digit, letter = code >= 48 and code <= 57, code >= 97 and code <= 122
	return if digit or letter then string.char(code) else ""
end

export type Key = { char: string, at: number }

-- Letras apertadas até `window` segundos antes de `now`, em ordem.
function LostKeys.recent(keys: { Key }, now: number, window: number): string
	local out = ""
	for _, key in keys do
		if now - key.at < window then
			out ..= key.char
		end
	end
	return out
end

return LostKeys
