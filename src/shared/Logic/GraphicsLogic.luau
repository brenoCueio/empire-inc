--!strict
--[[
	GraphicsLogic: regras puras do menu de gráficos.
	Escolha salva = { p = nível ou "auto", o = { opção = degrau }, v = { canal = 0..10 } }.
	`o` e `v` só guardam o que foi mudado à mão.
]]

local Graphics = if script ~= nil
	then require(script.Parent.Parent.Config.Graphics)
	else (require :: any)("../Config/Graphics")

local GraphicsLogic = {}

export type Choice = { p: string, o: { [string]: number }, v: { [string]: number } }
export type Auto = { level: number, low: number, high: number, hold: number }

local options: { [string]: any } = {}
for _, option in Graphics.OPTIONS do
	options[option.id] = option
end
local volumes: { [string]: boolean } = {}
for _, id in Graphics.VOLUMES do
	volumes[id] = true
end

function GraphicsLogic.new(): Choice
	return { p = "auto", o = {}, v = {} }
end

local function step(value: any, low: number, high: number): boolean
	return type(value) == "number" and value % 1 == 0 and value >= low and value <= high
end

function GraphicsLogic.isValid(c: any): boolean
	if type(c) ~= "table" or type(c.o) ~= "table" or type(c.v) ~= "table" then
		return false
	end
	if c.p ~= "auto" and (type(c.p) ~= "string" or not Graphics.PRESETS[c.p]) then
		return false
	end
	for id, value in c.o do
		if not options[id] or not step(value, 1, #options[id].values) then
			return false
		end
	end
	for id, value in c.v do
		if not volumes[id] or not step(value, 0, Graphics.VOLUME_MAX) then
			return false
		end
	end
	return true
end

-- Cópia só com os campos conhecidos (o que chega do cliente vai para o perfil).
function GraphicsLogic.clean(c: Choice): Choice
	return { p = c.p, o = table.clone(c.o), v = table.clone(c.v) }
end

function GraphicsLogic.levelName(c: Choice, autoLevel: number): string
	return if c.p == "auto" then Graphics.LEVELS[autoLevel] else c.p
end

-- Degrau em uso de uma opção.
function GraphicsLogic.stepOf(c: Choice, id: string, autoLevel: number): number
	return c.o[id] or Graphics.PRESETS[GraphicsLogic.levelName(c, autoLevel)][id]
end

function GraphicsLogic.value(c: Choice, id: string, autoLevel: number): number
	return options[id].values[GraphicsLogic.stepOf(c, id, autoLevel)]
end

-- Volume final de um canal, de 0 a 1.
function GraphicsLogic.volume(c: Choice, id: string): number
	local function of(channel: string): number
		return (c.v[channel] or (Graphics.VOLUME_DEFAULT :: any)[channel]) / Graphics.VOLUME_MAX
	end
	return if id == "master" then of("master") else of("master") * of(id)
end

function GraphicsLogic.autoNew(touch: boolean): Auto
	local A = Graphics.AUTO
	return { level = if touch then A.START_TOUCH else A.START_PC, low = 0, high = 0, hold = 0 }
end

-- Uma medida de AUTO.SAMPLE segundos. true = mudou de nível.
function GraphicsLogic.autoSample(auto: Auto, fps: number, touch: boolean): boolean
	local A = Graphics.AUTO
	auto.hold = math.max(0, auto.hold - A.SAMPLE)
	auto.low = if fps < (if touch then A.DOWN_TOUCH else A.DOWN_PC) then auto.low + 1 else 0
	auto.high = if fps >= A.UP then auto.high + 1 else 0
	if auto.low >= A.DOWN_AFTER and auto.level > 1 then
		auto.level -= 1
		auto.low, auto.high, auto.hold = 0, 0, A.HOLD
		return true
	end
	local top = if touch then A.MAX_TOUCH else A.MAX_PC
	if auto.high >= A.UP_AFTER and auto.hold <= 0 and auto.level < top then
		auto.level += 1
		auto.low, auto.high = 0, 0
		return true
	end
	return false
end

return GraphicsLogic
