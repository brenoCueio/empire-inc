--!strict
--[[
	Mode: modo atual da interface ("play", "build", "expand").
	Só um modo de câmera/edição fica ativo por vez; os controllers escutam.
]]

local Mode = {}

export type Name = "play" | "build" | "expand"

local current: Name = "play"
local listeners: { (Name, Name) -> () } = {}

function Mode.get(): Name
	return current
end

function Mode.set(mode: Name)
	if mode == current then
		return
	end
	local previous = current
	current = mode
	for _, listener in listeners do
		task.spawn(listener, mode, previous)
	end
end

function Mode.toggle(mode: Name)
	Mode.set(if current == mode then "play" else mode)
end

function Mode.subscribe(listener: (Name, Name) -> ())
	table.insert(listeners, listener)
end

return Mode
