--!strict
--[[
	WorldService: monta a Empire City quando o servidor liga (CityBuilder +
	TerrainBuilder) e cuida do ciclo de dia e noite. O mapa vive no código
	(planta em Shared.Config.City), não num arquivo do Studio.
]]

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local GameConfig = require(ReplicatedStorage.Shared.Config.Game)
local AssetLibrary = require(ReplicatedStorage.Shared.Build.AssetLibrary)
local CityBuilder = require(script.Parent.Parent.Core.CityBuilder)
local TerrainBuilder = require(script.Parent.Parent.Core.TerrainBuilder)

local WorldService = {}

local territories: { [string]: Model } = {}
local spawnLocation: SpawnLocation
local lampLights: { PointLight } = {}
local lampHeads: { BasePart } = {}
local lightsOn: boolean? = nil

local function setLamps(on: boolean)
	if lightsOn == on then
		return
	end
	lightsOn = on
	for _, light in lampLights do
		light.Enabled = on
	end
	for _, head in lampHeads do
		head.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

function WorldService.init()
	-- Remove a Baseplate padrão, se existir, para não sobrepor a cidade.
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate then
		baseplate:Destroy()
	end
	local rbx = {
		Instance = Instance,
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = Color3,
		Enum = Enum,
		UDim2 = UDim2,
	}
	local result = CityBuilder.build(rbx, City, Estate, Workspace, AssetLibrary.place)
	territories = result.territories
	spawnLocation = result.spawn
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		TerrainBuilder.build(rbx, terrain, City)
	end

	for _, lamp in result.root.StreetLights:GetChildren() do
		local head = lamp:FindFirstChild("Head")
		local light = head and head:FindFirstChild("Light")
		if head and light then
			table.insert(lampHeads, head :: BasePart)
			table.insert(lampLights, light :: PointLight)
		end
	end

	Lighting.ClockTime = GameConfig.DAY_START_CLOCK
	Lighting.Brightness = 2.2
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 150, 160)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.4
	print(
		`[WorldService] {City.NAME} montada: {result.partCount} peças, {#City.territories()} territórios`
	)
end

function WorldService.start()
	-- Ciclo de dia e noite: um dia inteiro dura DAY_LENGTH_MINUTES.
	task.spawn(function()
		local hoursPerSecond = 24 / (GameConfig.DAY_LENGTH_MINUTES * 60)
		while true do
			local dt = task.wait(1)
			Lighting.ClockTime = (Lighting.ClockTime + dt * hoursPerSecond) % 24
			local clock = Lighting.ClockTime
			setLamps(clock >= 17.8 or clock < 6.4)
		end
	end)
	setLamps(Lighting.ClockTime >= 17.8 or Lighting.ClockTime < 6.4)
end

function WorldService.getTerritory(id: string): Model?
	return territories[id]
end

function WorldService.getSpawn(): SpawnLocation
	return spawnLocation
end

-- Ponto na calçada de entrada do território, olhando para dentro.
function WorldService.entrance(id: string): CFrame?
	local t = City.territoryById(id)
	if not t then
		return nil
	end
	local x, z = City.entrance(t)
	local y = City.GROUND_Y + 4
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(t.x, y, t.z))
end

return WorldService
