--!strict
--[[
	Net: acesso aos RemoteEvents (pasta ReplicatedStorage.Remotes) no cliente.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = {}

local folder: Instance? = nil

function Net.remote(name: string): RemoteEvent
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return (folder :: Instance):WaitForChild(name) :: RemoteEvent
end

function Net.fire(name: string, ...: any)
	Net.remote(name):FireServer(...)
end

return Net
