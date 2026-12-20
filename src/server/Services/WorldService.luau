--!strict
--[[
	WorldService: monta a cidade quando o servidor liga (CityBuilder) e
	ajusta a iluminação. O mapa vive no código, não num arquivo do Studio.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local CityBuilder = require(script.Parent.Parent.Core.CityBuilder)

local WorldService = {}

local lots: { [string]: Model } = {}
local spawnLocation: SpawnLocation

function WorldService.init()
	-- Remove a Baseplate padrão, se existir, para não sobrepor a cidade.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local result = CityBuilder.build({
		Instance = Instance,
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = Color3,
		Enum = Enum,
		UDim2 = UDim2,
	}, City, Workspace)
	lots = result.lots
	spawnLocation = result.spawn

	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.2
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	print(`[WorldService] cidade montada: {result.partCount} peças, {#City.slots()} terrenos`)
end

function WorldService.getLot(slotId: string): Model?
	return lots[slotId]
end

function WorldService.getSpawn(): SpawnLocation
	return spawnLocation
end

-- Ponto em frente à placa de um terreno, para onde o jogador é levado.
function WorldService.lotEntrance(slotId: string): CFrame?
	local slot = City.slotById(slotId)
	if not slot then
		return nil
	end
	local x = slot.x + slot.frontX * (City.LOT_SIZE / 2 + 4)
	local y = City.GROUND_Y + 4
	return CFrame.lookAt(Vector3.new(x, y, slot.z), Vector3.new(slot.x, y, slot.z))
end

return WorldService
