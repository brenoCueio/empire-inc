--!strict
--[[
	PromptText: texto dos avisos de interação (ProximityPrompt) no idioma de
	quem olha, não do dono nem do servidor.

	O servidor (ou o cliente) grava só as CHAVES em atributos; o cliente de
	cada jogador traduz na hora em que o aviso aparece e quando o idioma muda
	(Controllers/PromptController). Parâmetros: P_<nome> (texto/número),
	M_<nome> (dinheiro, formatado no idioma) e K_<nome> (outra chave a traduzir).
	O teste PromptTextSpec barra ActionText/ObjectText fixos fora daqui.
]]

local Strings = require(script.Parent.Parent.Localization.Strings)
local Format = require(script.Parent.Format)

local PromptText = {}

export type Params = { [string]: string | number }

-- Grava chaves e parâmetros. params: { name = "@dealer.model.x", amount = "$1200" }
-- usa prefixos: "@" = chave para traduzir, "$" + número = dinheiro.
function PromptText.set(prompt: ProximityPrompt, action: string, object: string?, params: Params?)
	prompt:SetAttribute("ActionKey", action)
	prompt:SetAttribute("ObjectKey", object or "")
	for name, value in params or {} do
		if type(value) == "string" and string.sub(value, 1, 1) == "@" then
			prompt:SetAttribute(`K_{name}`, string.sub(value, 2))
		elseif type(value) == "string" and string.sub(value, 1, 1) == "$" then
			prompt:SetAttribute(`M_{name}`, tonumber(string.sub(value, 2)) or 0)
		else
			prompt:SetAttribute(`P_{name}`, value)
		end
	end
	PromptText.apply(prompt, nil)
end

-- Traduz para o idioma dado (nil = idioma padrão, usado só até o cliente aplicar).
function PromptText.apply(prompt: ProximityPrompt, locale: string?)
	local action = prompt:GetAttribute("ActionKey")
	if type(action) ~= "string" then
		return
	end
	local loc = locale or "pt-br"
	local params: { [string]: any } = {}
	for name, value in prompt:GetAttributes() do
		local kind, key = string.match(name, "^([PMK])_(.+)$")
		if kind == "P" then
			params[key :: string] = value
		elseif kind == "M" and type(value) == "number" then
			params[key :: string] = Format.money(value, loc)
		elseif kind == "K" and type(value) == "string" then
			params[key :: string] = Strings.get(value, loc)
		end
	end
	prompt.ActionText = Strings.get(action, loc, params)
	local object = prompt:GetAttribute("ObjectKey")
	prompt.ObjectText = if type(object) == "string" and object ~= ""
		then Strings.get(object, loc, params)
		else ""
end

return PromptText
