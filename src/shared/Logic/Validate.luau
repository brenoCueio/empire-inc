--!strict
--[[
	Validate: checagem de argumentos vindos do cliente.

	Tudo que chega por RemoteEvent é suspeito. Cada função devolve true só se o
	valor for exatamente do tipo e do intervalo esperados.
	Módulo PURO (testado com Lune).
]]

local Validate = {}

function Validate.finiteNumber(v: any, min: number, max: number): boolean
	return type(v) == "number"
		and v == v
		and v ~= math.huge
		and v ~= -math.huge
		and v >= min
		and v <= max
end

function Validate.integer(v: any, min: number, max: number): boolean
	return Validate.finiteNumber(v, min, max) and math.floor(v) == v
end

function Validate.string(v: any, maxLength: number, pattern: string?): boolean
	if type(v) ~= "string" or #v == 0 or #v > maxLength then
		return false
	end
	if pattern and not string.match(v, pattern) then
		return false
	end
	return true
end

-- Identificador simples: letras, números, "_" e "-".
function Validate.identifier(v: any, maxLength: number?): boolean
	return Validate.string(v, maxLength or 64, "^[%w_%-]+$")
end

function Validate.oneOf(v: any, allowed: { [string]: boolean }): boolean
	return type(v) == "string" and allowed[v] == true
end

function Validate.boolean(v: any): boolean
	return type(v) == "boolean"
end

return Validate
