--!strict
--[[
	Net: acesso aos RemoteEvents (pasta ReplicatedStorage.Remotes) no cliente.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local folder: Instance? = nil

-- Retorno sonoro imediato de ações do Construir (o servidor ainda valida).
local ACTION_SOUND: { [string]: string } = {
	PlaceItem = "place",
	MoveItem = "place",
	MoveItems = "place",
	RestoreItem = "place",
	RemoveItem = "sell",
	PaintItem = "click",
	PaintAccent = "click",
}
local soundPlayer: ((string) -> ())? = nil

-- O SoundController se registra aqui (evita require circular).
function Net.setSoundPlayer(play: (string) -> ())
	soundPlayer = play
end

function Net.remote(name: string): RemoteEvent
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return (folder :: Instance):WaitForChild(name) :: RemoteEvent
end

function Net.fire(name: string, ...: any)
	Net.remote(name):FireServer(...)
	local key = ACTION_SOUND[name]
	if key and soundPlayer then
		soundPlayer(key)
	end
end

return Net
