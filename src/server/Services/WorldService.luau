--!strict
--[[
	WorldService: monta a Empire City quando o servidor liga (CityBuilder +
	TerrainBuilder) e cuida do ciclo de dia e noite. O mapa vive no código
	(planta em Shared.Config.City), não num arquivo do Studio.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local GameConfig = require(ReplicatedStorage.Shared.Config.Game)
local AssetLibrary = require(ReplicatedStorage.Shared.Build.AssetLibrary)
local CityBuilder = require(script.Parent.Parent.Core.CityBuilder)
local TerrainBuilder = require(script.Parent.Parent.Core.TerrainBuilder)

local WorldService = {}

local updateAtmosphere: (number) -> ()

local territories: { [string]: Model } = {}
local spawnLocation: SpawnLocation
local lampLights: { PointLight } = {}
local lampHeads: { BasePart } = {}
local lightsOn: boolean? = nil

-- Luzes dos itens construídos (atributos Night/NightGlow do ItemModel).
local function applyNightTo(root: Instance, on: boolean)
	for _, d in root:GetDescendants() do
		if d:GetAttribute("Night") == true and (d:IsA("Light") or d:IsA("Fire")) then
			(d :: any).Enabled = on
		elseif d:GetAttribute("NightGlow") == true and d:IsA("BasePart") then
			d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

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
	for _, model in territories do
		local items = model:FindFirstChild("Items")
		if items then
			applyNightTo(items, on)
		end
	end
end

-- Item recém-construído segue o horário (aceso só à noite).
function WorldService.applyNight(model: Instance)
	applyNightTo(model, lightsOn == true)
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
	-- Tecnologia de luz, atmosfera e efeitos ficam no default.project.json.
	Lighting.Brightness = 2.6
	Lighting.OutdoorAmbient = Color3.fromRGB(140, 145, 160)
	print(
		`[WorldService] {City.NAME} montada: {result.partCount} peças, {#City.territories()} territórios`
	)
end

-- Entardecer e noite (QA do PC: às 18h30 o céu já estava preto e a fachada
-- escura). O sol do Roblox se põe por volta das 18h, então compensamos:
-- 16h30-20h tem luz quente ("hora dourada") e a noite só fecha às 20h30,
-- com luz ambiente azulada que ainda deixa ver as fachadas.
local DAY_ATMO = { color = Color3.fromRGB(199, 212, 230), decay = Color3.fromRGB(107, 115, 140) }
local DUSK_ATMO = { color = Color3.fromRGB(240, 186, 140), decay = Color3.fromRGB(150, 96, 90) }
local NIGHT_ATMO = { color = Color3.fromRGB(34, 40, 66), decay = Color3.fromRGB(16, 18, 32) }
local DAY_AMBIENT = Color3.fromRGB(140, 145, 160)
local DUSK_AMBIENT = Color3.fromRGB(182, 160, 148)
local DUSK_TINT = Color3.fromRGB(255, 212, 176)
local NIGHT_AMBIENT = Color3.fromRGB(96, 102, 134)

local function ramp(x: number, from: number, to: number): number
	return math.clamp((x - from) / (to - from), 0, 1)
end

-- Fatores do horário: dusk (0..1, pico 18h) e night (0 de dia, 1 à noite).
function WorldService.skyFactors(clock: number): (number, number)
	local dusk, night
	if clock >= 12 then
		dusk = if clock < 18.6 then ramp(clock, 16.5, 18.6) else 1 - ramp(clock, 18.6, 21)
		night = ramp(clock, 19.8, 21.2)
	else
		dusk = if clock > 6 then 1 - ramp(clock, 6, 7.5) else ramp(clock, 4.5, 6)
		night = 1 - ramp(clock, 4.8, 6.2)
	end
	return dusk, night
end

updateAtmosphere = function(clock: number)
	local dusk, night = WorldService.skyFactors(clock)
	Lighting.OutdoorAmbient = DAY_AMBIENT:Lerp(DUSK_AMBIENT, dusk):Lerp(NIGHT_AMBIENT, night)
	-- QA de tela 0ao: o entardecer saía claro. Agora o fim de tarde escurece
	-- um pouco e esquenta a imagem (tom laranja); a noite volta a clarear o
	-- suficiente para jogar.
	local warm = dusk * (1 - night)
	Lighting.ExposureCompensation = -0.35 * warm + 0.25 * night
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if grade then
		grade.TintColor = Color3.new(1, 1, 1):Lerp(DUSK_TINT, warm)
		grade.Brightness = 0.02 - 0.04 * warm
		grade.Saturation = 0.12 + 0.12 * warm
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmosphere then
		return
	end
	atmosphere.Color = DAY_ATMO.color:Lerp(DUSK_ATMO.color, dusk):Lerp(NIGHT_ATMO.color, night)
	atmosphere.Decay = DAY_ATMO.decay:Lerp(DUSK_ATMO.decay, dusk):Lerp(NIGHT_ATMO.decay, night)
	atmosphere.Density = 0.22 + 0.06 * night
	atmosphere.Haze = 0.5 * (1 - night) + 0.8 * dusk * (1 - night)
	atmosphere.Glare = 0.6 * dusk * (1 - night)
end

-- Hora do céu do Roblox para a hora do jogo. O sol do Roblox some por volta
-- das 17h50 e às 18h o céu já tem estrelas (QA do PC). O fim de tarde do
-- jogo anda devagar no céu: das 16h às 18h12 o sol desce até ficar baixo
-- e alaranjado (céu 17h30, QA de tela 0ao: antes às 18h12 o céu estava em
-- 17h08, ainda claro), fica baixo até 19h36 e se põe entre 19h36 e 21h.
-- Fora disso as horas são iguais.
function WorldService.skyClock(clock: number): number
	if clock >= 16 and clock < 18.2 then
		return 16 + (clock - 16) * (17.5 - 16) / 2.2
	elseif clock >= 18.2 and clock < 19.6 then
		return 17.5 + (clock - 18.2) * (17.7 - 17.5) / 1.4
	elseif clock >= 19.6 and clock < 21 then
		return 17.7 + (clock - 19.6) * (21 - 17.7) / 1.4
	end
	return clock
end

local gameClock = GameConfig.DAY_START_CLOCK
local function applyClock(clock: number)
	gameClock = clock % 24
	Lighting.ClockTime = WorldService.skyClock(gameClock)
	Lighting:SetAttribute("GameClock", gameClock)
	setLamps(gameClock >= 17.8 or gameClock < 6.4)
	updateAtmosphere(gameClock)
end

function WorldService.start()
	-- Ciclo de dia e noite: um dia inteiro dura DAY_LENGTH_MINUTES.
	task.spawn(function()
		local hoursPerSecond = 24 / (GameConfig.DAY_LENGTH_MINUTES * 60)
		while true do
			local dt = task.wait(1)
			applyClock(gameClock + dt * hoursPerSecond)
		end
	end)
	applyClock(gameClock)
end

-- Ferramenta de teste: pula o relógio (ex.: 18,2 = entardecer, a cena piloto).
function WorldService.setClock(clock: number)
	applyClock(clock)
end

function WorldService.getClock(): number
	return gameClock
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
	-- Procura um lugar livre na calçada: a fachada da empresa (vitrine, vasos)
	-- pode encostar no ponto padrão e prender o personagem.
	local params: OverlapParams? = nil
	pcall(function()
		local op = OverlapParams.new()
		op.FilterType = Enum.RaycastFilterType.Exclude
		local list = {}
		for _, p in Players:GetPlayers() do
			if p.Character then
				table.insert(list, p.Character)
			end
		end
		op.FilterDescendantsInstances = list
		params = op
	end)
	if not params then
		return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(t.x, y, t.z))
	end
	-- (avanço para a rua, deslocamento ao longo da calçada)
	for _, o in { { 0, 0 }, { 0, 10 }, { 0, -10 }, { 0, 20 }, { 0, -20 }, { 6, 0 }, { 6, 14 } } do
		local px = x + t.faceX * o[1] - t.faceZ * o[2]
		local pz = z + t.faceZ * o[1] + t.faceX * o[2]
		local free = true
		pcall(function()
			local hits = Workspace:GetPartBoundsInBox(
				CFrame.new(px, y + 0.5, pz),
				Vector3.new(4, 5, 4),
				params
			)
			for _, part in hits do
				if part.CanCollide then
					free = false
					break
				end
			end
		end)
		if free then
			x, z = px, pz
			break
		end
	end
	return CFrame.lookAt(Vector3.new(x, y, z), Vector3.new(t.x, y, t.z))
end

return WorldService
