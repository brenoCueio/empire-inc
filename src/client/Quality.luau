--!strict
--[[
	Quality: qualidade gráfica em uso neste aparelho. Os controllers leem
	`Quality.value(...)` na hora de desenhar; quem muda é o SettingsController.
	Sem escolha ainda, vale o nível de sempre (alto).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GraphicsLogic = require(ReplicatedStorage.Shared.Logic.GraphicsLogic)

local Quality = {}

local choice: GraphicsLogic.Choice = GraphicsLogic.new()
local autoLevel = 4
local listeners: { () -> () } = {}

function Quality.choice(): GraphicsLogic.Choice
	return choice
end

function Quality.autoLevel(): number
	return autoLevel
end

function Quality.set(new: GraphicsLogic.Choice, level: number)
	choice = new
	autoLevel = level
	for _, listener in listeners do
		task.spawn(listener)
	end
end

function Quality.value(id: string): number
	return GraphicsLogic.value(choice, id, autoLevel)
end

-- Partículas de um efeito com `n` no nível alto.
function Quality.particles(n: number): number
	return math.floor(n * Quality.value("particles") * Quality.value("effects") + 0.5)
end

function Quality.subscribe(listener: () -> ())
	table.insert(listeners, listener)
end

return Quality
