--!strict
--[[
	ClientState: guarda o último estado enviado pelo servidor e avisa os
	controllers quando ele muda. O cliente só lê; quem decide é o servidor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local ClientState = {}

local current: Types.ClientState? = nil
local listeners: { (Types.ClientState) -> () } = {}

function ClientState.get(): Types.ClientState?
	return current
end

function ClientState.set(state: Types.ClientState)
	current = state
	for _, listener in listeners do
		task.spawn(listener, state)
	end
end

-- Chama listener agora (se já houver estado) e a cada mudança.
function ClientState.subscribe(listener: (Types.ClientState) -> ())
	table.insert(listeners, listener)
	if current then
		task.spawn(listener, current)
	end
end

function ClientState.locale(): string
	return if current then current.locale else "en"
end

return ClientState
