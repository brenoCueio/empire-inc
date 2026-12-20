--!strict
--[[
	NetService: cria os RemoteEvents do catálogo Shared.Net.Remotes numa pasta
	ReplicatedStorage.Remotes. Nenhum outro lugar cria remotes.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)

local NetService = {}

local folder: Folder
local events: { [string]: RemoteEvent } = {}

function NetService.init()
	folder = Instance.new("Folder")
	folder.Name = "Remotes"
	for name in Remotes do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		events[name] = remote
	end
	folder.Parent = ReplicatedStorage
end

function NetService.get(name: string): RemoteEvent
	local remote = events[name]
	assert(remote, `Remote desconhecido: {name}`)
	return remote
end

return NetService
